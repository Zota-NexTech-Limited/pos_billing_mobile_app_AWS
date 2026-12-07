import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/purchase_order/purchase_order_bloc/purchase_order_bloc.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/app_bars/header_action_button.dart';
import 'package:pos_billing/components/billing/billing_list_skeleton.dart';
import 'package:pos_billing/components/billing/stat_strip.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/scrollable_state_view.dart';
import 'package:pos_billing/components/dropdown_components/column_selector_dropdown.dart';
import 'package:pos_billing/components/party/party_list_footer.dart';
import 'package:pos_billing/components/purchase_order/po_add_to_cart_sheet.dart';
import 'package:pos_billing/components/purchase_order/po_filter_sheet.dart';
import 'package:pos_billing/components/purchase_order/po_item_tile.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/po_cart_store.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/ui/purchase_order/po_cart_screen.dart';

enum PoPickMode { belowMin, all }

/// Step 1 – pick items for the PO, shown as tiles (code, available, min, max in the
/// purchasing unit):
///   * Below Min – every item under its min level, with "Select all"
///   * All Items – the item list (GET /items) as soon as the tab opens; typing a name / code
///                 switches to the search API (GET /items/search). Both are paged.
/// Filters (vendor, category, manufacturer, molecule, min-max level, near expiry, fast moving)
/// sit behind the filter button. Adding an item asks for quantity / unit / rate first.
class PoItemPickerScreen extends StatefulWidget {
  const PoItemPickerScreen({super.key});

  @override
  State<PoItemPickerScreen> createState() => _PoItemPickerScreenState();
}

class _PoItemPickerScreenState extends State<PoItemPickerScreen> {
  late PurchaseOrderBloc bloc;
  final PoCartStore cart = PoCartStore.instance;

  PoPickMode mode = PoPickMode.belowMin;
  PoItemFilter filter = PoItemFilter.none;
  PoFilterOptions? filterOptions;

  // Below min
  List<PoCatalogItem> belowMin = [];
  int hubItemCount = 0;
  bool belowMinLoading = false;
  String? belowMinError;
  int belowMinSeq = 0;
  final TextEditingController filterController = TextEditingController();

  // All items (list / search)
  final TextEditingController searchController = TextEditingController();
  final ScrollController allScroll = ScrollController();
  ItemSearchField searchField = ItemSearchField.name;
  List<PoCatalogItem> items = [];
  Timer? debounce;
  int allSeq = 0;
  static const int pageSize = 20;
  int nextOffset = 0;
  bool allLoaded = false; // the All Items tab has loaded at least once
  bool allLoading = false; // first page
  bool loadingMore = false;
  bool hasMore = false;
  String? allError;
  String? loadMoreError;

  /// What the All Items list shows: the typed text when it's 2+ characters, else nothing
  /// (→ the plain item list).
  String get activeTerm {
    final q = searchController.text.trim();
    return q.length >= 2 ? q : '';
  }

  @override
  void initState() {
    super.initState();
    bloc = BlocProvider.of<PurchaseOrderBloc>(context);
    cart.addListener(onCartChanged);
    cart.ensureLoaded();
    allScroll.addListener(onAllScroll);
    loadBelowMin();
    bloc.add(const LoadPoFilterOptionsEvent());
  }

  @override
  void dispose() {
    cart.removeListener(onCartChanged);
    debounce?.cancel();
    filterController.dispose();
    searchController.dispose();
    allScroll.dispose();
    super.dispose();
  }

  void onCartChanged() {
    if (mounted) setState(() {});
  }

  void onModeChanged(PoPickMode m) {
    setState(() => mode = m);
    // All Items: load the item list the first time the tab opens
    if (m == PoPickMode.all && !allLoaded && !allLoading) loadAll();
  }

  ///****************************************************
  /// Below min

  void loadBelowMin({bool refresh = false}) {
    belowMinSeq++;
    bloc.add(LoadBelowMinItemsEvent(seq: belowMinSeq, refresh: refresh));
  }

  /// Below-min items after the text box and the filters that make sense here
  /// (vendor, category, manufacturer, fast moving).
  List<PoCatalogItem> get visibleBelowMin {
    final q = filterController.text.trim().toLowerCase();
    final f = filter;
    final list = belowMin.where((i) {
      if (q.isNotEmpty &&
          !i.item.itemCode.toLowerCase().contains(q) &&
          !i.item.itemName.toLowerCase().contains(q)) {
        return false;
      }
      if (f.vendorId.isNotEmpty && i.preferredVendorId != f.vendorId) return false;
      if (f.category.isNotEmpty && i.itemCategory != f.category) return false;
      if (f.manufacturerId.isNotEmpty && i.manufacturerId != f.manufacturerId) return false;
      return true;
    }).toList();
    if (f.fastMoving) list.sort((a, b) => b.avgSalesPerDay.compareTo(a.avgSalesPerDay));
    return list;
  }

  /// Items "Select all" adds: can go on a PO and aren't already on order.
  List<PoCatalogItem> get selectable => visibleBelowMin
      .where((i) => i.purchaseUom != null && !i.fromHub && !i.alreadyOnOrder)
      .toList();

  bool get allSelected =>
      selectable.isNotEmpty && selectable.every((i) => cart.contains(i.id));

  void toggleSelectAll() {
    if (allSelected) {
      for (final i in selectable) {
        cart.remove(i.id);
      }
      AppToast.info(context, 'Removed below-min items from the cart');
      return;
    }
    final added = cart.addAll(selectable.map((i) => PoCartItem.fromCatalog(i)));
    AppToast.success(
      context,
      added == 0
          ? 'Already in the cart'
          : 'Added $added item${added == 1 ? '' : 's'} with suggested quantities – tap an item to change it',
    );
  }

  ///****************************************************
  /// All items (list / search)

  /// First page of the item list (no text) or of the search (text).
  void loadAll() {
    debounce?.cancel();
    allSeq++;
    nextOffset = 0;
    setState(() {
      allLoaded = true;
      allLoading = true;
      loadingMore = false;
      allError = null;
      loadMoreError = null;
      items = [];
    });
    bloc.add(
      BrowsePoItemsEvent(
        field: searchField,
        term: activeTerm,
        filter: filter,
        limit: pageSize,
        offset: 0,
        seq: allSeq,
      ),
    );
  }

  void loadMore() {
    if (allLoading || loadingMore || !hasMore) return;
    setState(() {
      loadingMore = true;
      loadMoreError = null;
    });
    bloc.add(
      BrowsePoItemsEvent(
        field: searchField,
        term: activeTerm,
        filter: filter,
        limit: pageSize,
        offset: nextOffset,
        seq: allSeq,
      ),
    );
  }

  void onAllScroll() {
    if (allScroll.position.pixels >= allScroll.position.maxScrollExtent - 300) loadMore();
  }

  /// Typing: 2+ characters → search API; cleared (or 1 character) → back to the item list.
  String _lastTerm = '';
  void onSearchChanged(String value) {
    final term = activeTerm;
    setState(() {});
    if (term == _lastTerm) return;
    _lastTerm = term;
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 350), loadAll);
  }

  void onSearchFieldChanged(ItemSearchField field) {
    if (field == searchField) return;
    setState(() => searchField = field);
    if (activeTerm.isNotEmpty) loadAll();
  }

  ///****************************************************
  /// Filters

  Future<void> openFilters() async {
    final f = await PoFilterSheet.show(
      context,
      current: filter,
      options: filterOptions,
      belowMinTab: mode == PoPickMode.belowMin,
    );
    if (f == null || !mounted) return;
    applyFilter(f);
  }

  void applyFilter(PoItemFilter f) {
    setState(() => filter = f);
    if (allLoaded) loadAll();
  }

  ///****************************************************
  /// Bloc

  void onStateChanged(BuildContext context, PurchaseOrderState state) {
    if (state is LoadBelowMinLoadingState && state.seq == belowMinSeq) {
      setState(() {
        belowMinLoading = true;
        belowMinError = null;
      });
    } else if (state is LoadBelowMinSuccessState && state.seq == belowMinSeq) {
      setState(() {
        belowMinLoading = false;
        belowMin = state.items;
        hubItemCount = state.hubItemCount;
      });
    } else if (state is LoadBelowMinFailedState && state.seq == belowMinSeq) {
      setState(() {
        belowMinLoading = false;
        belowMinError = state.message;
      });
    } else if (state is BrowsePoItemsSuccessState && state.seq == allSeq) {
      setState(() {
        if (state.offset == 0) {
          items = state.page.items;
        } else {
          final seen = items.map((e) => e.id).toSet();
          items = [...items, ...state.page.items.where((e) => seen.add(e.id))];
        }
        nextOffset = state.page.nextOffset;
        hasMore = state.page.hasMore;
        allLoading = false;
        loadingMore = false;
      });
      // a filtered page can come back short – keep filling until the screen has enough
      if (hasMore && items.length < pageSize) loadMore();
    } else if (state is BrowsePoItemsFailedState && state.seq == allSeq) {
      setState(() {
        if (state.offset == 0) {
          allError = state.message;
        } else {
          loadMoreError = state.message;
        }
        allLoading = false;
        loadingMore = false;
      });
    } else if (state is LoadPoFilterOptionsSuccessState) {
      setState(() => filterOptions = state.options);
    }
  }

  ///****************************************************
  /// Cart

  /// Add: ask for quantity / unit / rate first (suggested quantity pre-filled).
  Future<void> addToCart(PoCatalogItem item) async {
    if (item.purchaseUom == null) {
      AppToast.warning(context, 'Set a UOM group for ${item.item.itemCode} in Product Info first');
      return;
    }
    final r = await PoAddToCartSheet.show(context, line: PoCartItem.fromCatalog(item));
    if (r == null || !mounted) return;
    if (r.action == PoCartSheetAction.save) {
      cart.upsert(r.line);
      AppToast.success(context, '${item.item.itemCode} added to the cart');
    }
  }

  /// Already in the cart: change quantity / unit / rate, or remove.
  Future<void> editCartItem(PoCatalogItem item) async {
    final existing = cart.find(item.id);
    if (existing == null) return addToCart(item);
    final r = await PoAddToCartSheet.show(context, line: existing, inCart: true);
    if (r == null || !mounted) return;
    if (r.action == PoCartSheetAction.remove) {
      cart.remove(item.id);
    } else {
      cart.upsert(r.line);
    }
  }

  Widget tile(PoCatalogItem item) {
    final line = cart.find(item.id);
    return PoItemTile(
      item: item,
      inCart: line != null,
      cartQty: line?.quantity,
      onAdd: () => addToCart(item),
      onEdit: () => editCartItem(item),
    );
  }

  Future<void> openCart() async {
    final placed = await Navigator.push<bool>(
      context,
      SlidePageRoute(
        page: BlocProvider(
          create: (context) => PurchaseOrderBloc(),
          child: const PoCartScreen(),
        ),
      ),
    );
    if (placed == true && mounted) Navigator.pop(context, true);
  }

  ///****************************************************
  /// UI

  @override
  Widget build(BuildContext context) {
    return BlocListener<PurchaseOrderBloc, PurchaseOrderState>(
      listener: onStateChanged,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              AppHeaderBar(
                title: 'Add items',
                subtitle: 'Pick items for the purchase order',
                onBack: () => Navigator.pop(context),
                actions: [
                  HeaderActionButton(
                    icon: Icons.tune_rounded,
                    tooltip: 'Filters',
                    badgeCount: filter.activeCount,
                    onTap: openFilters,
                  ),
                  HeaderActionButton(
                    icon: Icons.shopping_cart_outlined,
                    tooltip: 'Cart',
                    badgeCount: cart.count,
                    onTap: openCart,
                  ),
                ],
                bottom: mode == PoPickMode.belowMin
                    ? AppSearchField(
                        controller: filterController,
                        hint: 'Filter below-min items',
                        onChanged: (_) => setState(() {}),
                        onClear: () => setState(filterController.clear),
                      )
                    : Row(
                        children: [
                          AppDropdownSelector<ItemSearchField>(
                            value: searchField,
                            items: ItemSearchField.values,
                            labelOf: (f) => f.label,
                            onSelected: onSearchFieldChanged,
                            width: 96,
                          ),
                          AppSpacing.gapXs,
                          Expanded(
                            child: AppSearchField(
                              controller: searchController,
                              hint: searchField == ItemSearchField.name
                                  ? 'Search item name'
                                  : 'Search item code',
                              onChanged: onSearchChanged,
                              onClear: () {
                                searchController.clear();
                                onSearchChanged('');
                              },
                            ),
                          ),
                        ],
                      ),
              ),
              AppSpacing.gapSm,
              ChoiceChipBar<PoPickMode>(
                selected: mode,
                onSelected: onModeChanged,
                options: [
                  ChipOption(
                    value: PoPickMode.belowMin,
                    label: 'Below Min',
                    count: belowMinLoading ? null : belowMin.length,
                  ),
                  const ChipOption(value: PoPickMode.all, label: 'All Items'),
                ],
              ),
              if (!filter.isEmpty) activeFilterRow(),
              Expanded(
                child: mode == PoPickMode.belowMin ? belowMinContent() : allContent(),
              ),
              bottomBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget activeFilterRow() {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, 0),
        children: [
          for (final c in filter.chips) ...[
            Chip(
              label: Text(c, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              backgroundColor: AppColors.accentLight,
              side: const BorderSide(color: AppColors.secondaryCardBorder),
              visualDensity: VisualDensity.compact,
            ),
            const SizedBox(width: 6),
          ],
          TextButton(
            onPressed: () => applyFilter(PoItemFilter.none),
            child: const Text(
              'Clear',
              style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  Widget belowMinContent() {
    if (belowMinLoading) return const BillingListSkeleton();
    if (belowMinError != null) {
      return ScrollableStateView(
        icon: Icons.cloud_off_rounded,
        iconColor: AppColors.error,
        title: 'Couldn\'t load below-min items',
        message: belowMinError,
        actionLabel: 'Try again',
        onAction: () => loadBelowMin(refresh: true),
      );
    }
    final list = visibleBelowMin;
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => Future.delayed(
        const Duration(milliseconds: 200),
        () => loadBelowMin(refresh: true),
      ),
      child: list.isEmpty
          ? ScrollableStateView(
              icon: Icons.inventory_2_outlined,
              title: belowMin.isEmpty ? 'Nothing below min' : 'No items found',
              message: belowMin.isEmpty
                  ? 'Every item with a min-max level is stocked. Use “All Items” to order anything else.'
                  : 'Try a different text or filter.',
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.lg,
              ),
              itemCount: list.length + 1,
              separatorBuilder: (_, _) => AppSpacing.gapSm,
              itemBuilder: (context, i) {
                if (i == 0) return selectAllRow(list.length);
                return tile(list[i - 1]);
              },
            ),
    );
  }

  Widget selectAllRow(int shown) {
    return Row(
      children: [
        Expanded(
          child: Text(
            '$shown item${shown == 1 ? '' : 's'} below min'
            '${hubItemCount > 0 ? ' · $hubItemCount from hub (stock transfer)' : ''}',
            style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
          ),
        ),
        TextButton.icon(
          onPressed: selectable.isEmpty ? null : toggleSelectAll,
          icon: Icon(
            allSelected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
            size: 18,
            color: selectable.isEmpty ? AppColors.iconDisabled : AppColors.primary,
          ),
          label: Text(
            allSelected ? 'Unselect all' : 'Select all',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: selectable.isEmpty ? AppColors.iconDisabled : AppColors.primary,
            ),
          ),
        ),
      ],
    );
  }

  Widget allContent() {
    if (allLoading && items.isEmpty) return const BillingListSkeleton();
    if (allError != null) {
      return ScrollableStateView(
        icon: Icons.cloud_off_rounded,
        iconColor: AppColors.error,
        title: activeTerm.isEmpty ? 'Couldn\'t load items' : 'Search failed',
        message: allError,
        actionLabel: 'Try again',
        onAction: loadAll,
      );
    }
    if (items.isEmpty && !hasMore) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => Future.delayed(const Duration(milliseconds: 200), loadAll),
        child: ScrollableStateView(
          icon: Icons.search_off_rounded,
          title: 'No items found',
          message: filter.isEmpty
              ? 'Try a different name or code.'
              : 'Try a different text, or clear some filters.',
        ),
      );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => Future.delayed(const Duration(milliseconds: 200), loadAll),
      child: ListView.separated(
        controller: allScroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        itemCount: items.length + 1,
        separatorBuilder: (_, _) => AppSpacing.gapSm,
        itemBuilder: (context, i) {
          if (i == items.length) {
            return PartyListFooter(
              isLoadingMore: loadingMore || (allLoading && items.isNotEmpty),
              hasReachedEnd: !hasMore,
              error: loadMoreError,
              onRetry: loadMore,
            );
          }
          return tile(items[i]);
        },
      ),
    );
  }

  Widget bottomBar() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.sm),
        decoration: const BoxDecoration(
          color: AppColors.cardBackground,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: AppPrimaryButton(
          label: cart.isEmpty
              ? 'Cart is empty'
              : 'View cart (${cart.count}) · Select vendor',
          icon: Icons.shopping_cart_checkout_rounded,
          onPressed: cart.isEmpty ? null : openCart,
        ),
      ),
    );
  }
}
