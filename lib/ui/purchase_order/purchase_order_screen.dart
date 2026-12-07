import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/purchase_order/purchase_order_bloc/purchase_order_bloc.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/app_bars/header_action_button.dart';
import 'package:pos_billing/components/auth/account_button.dart';
import 'package:pos_billing/components/billing/billing_list_skeleton.dart';
import 'package:pos_billing/components/billing/stat_strip.dart';
import 'package:pos_billing/components/common/scrollable_state_view.dart';
import 'package:pos_billing/components/purchase_order/po_card.dart';
import 'package:pos_billing/components/purchase_order/purchase_segment_toggle.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/po_cart_store.dart';
import 'package:pos_billing/helper/tab_activation.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';
import 'package:pos_billing/ui/purchase_order/po_cart_screen.dart';
import 'package:pos_billing/ui/purchase_order/po_detail_screen.dart';
import 'package:pos_billing/ui/purchase_order/po_item_picker_screen.dart';

enum PoFilter { all, open, draft, closed }

/// Purchase tab – purchase orders of this store, the draft cart and "New PO".
///
/// Flow (as agreed with Deepika): pick items from tiles (below-min with "select all", or
/// search) → cart (the draft) → select vendor (preferred vendor pre-filled) → place PO.
class PurchaseOrderScreen extends StatefulWidget {
  const PurchaseOrderScreen({super.key});

  @override
  State<PurchaseOrderScreen> createState() => _PurchaseOrderScreenState();
}

class _PurchaseOrderScreenState extends State<PurchaseOrderScreen> {
  late PurchaseOrderBloc bloc;
  final PoCartStore cart = PoCartStore.instance;

  final TextEditingController searchController = TextEditingController();
  List<PurchaseOrderModel> orders = [];
  bool isLoading = false;
  bool isError = false;
  String errorMessage = '';
  int seq = 0;
  PoFilter filter = PoFilter.all;

  @override
  void initState() {
    super.initState();
    bloc = BlocProvider.of<PurchaseOrderBloc>(context);
    TabActivation.current.addListener(onTabActivated);
    TabActivation.purchaseSegment.addListener(onTabActivated);
    cart.addListener(onCartChanged);
    cart.ensureLoaded();
    callEvent();
  }

  @override
  void dispose() {
    TabActivation.current.removeListener(onTabActivated);
    TabActivation.purchaseSegment.removeListener(onTabActivated);
    cart.removeListener(onCartChanged);
    searchController.dispose();
    super.dispose();
  }

  void onCartChanged() {
    if (mounted) setState(() {});
  }

  void onTabActivated() {
    if (TabActivation.current.value == TabActivation.purchase &&
        TabActivation.purchaseSegment.value == TabActivation.purchaseOrders &&
        mounted) {
      cart.ensureLoaded();
      callEvent();
    }
  }

  void callEvent() {
    seq++;
    bloc.add(GetPurchaseOrderListEvent(seq: seq));
  }

  Future<void> openNewPo() async {
    final placed = await Navigator.push<bool>(
      context,
      SlidePageRoute(
        page: BlocProvider(
          create: (context) => PurchaseOrderBloc(),
          child: const PoItemPickerScreen(),
        ),
      ),
    );
    if (placed == true && mounted) callEvent();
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
    if (placed == true && mounted) callEvent();
  }

  Future<void> openDetail(PurchaseOrderModel o) async {
    final changed = await Navigator.push<bool>(
      context,
      SlidePageRoute(
        page: BlocProvider(
          create: (context) => PurchaseOrderBloc(),
          child: PoDetailScreen(id: o.id),
        ),
      ),
    );
    if (changed == true && mounted) callEvent();
  }

  void onStateChanged(BuildContext context, PurchaseOrderState state) {
    if (state is GetPurchaseOrderListLoadingState && state.seq == seq) {
      setState(() {
        isLoading = orders.isEmpty;
        isError = false;
      });
    } else if (state is GetPurchaseOrderListSuccessState && state.seq == seq) {
      setState(() {
        orders = state.orders;
        isLoading = false;
        isError = false;
      });
    } else if (state is GetPurchaseOrderListFailedState && state.seq == seq) {
      setState(() {
        isLoading = false;
        isError = orders.isEmpty;
        errorMessage = state.message;
      });
    }
  }

  bool _matches(PurchaseOrderModel o, PoFilter f) => switch (f) {
    PoFilter.all => true,
    PoFilter.open => o.status.isOpen && o.status != PoStatus.draft,
    PoFilter.draft => o.status == PoStatus.draft,
    PoFilter.closed => !o.status.isOpen,
  };

  int _count(PoFilter f) => orders.where((o) => _matches(o, f)).length;

  List<PurchaseOrderModel> get visible {
    final q = searchController.text.trim().toLowerCase();
    return orders.where((o) {
      if (!_matches(o, filter)) return false;
      if (q.isEmpty) return true;
      return o.poNumber.toLowerCase().contains(q) ||
          o.vendorName.toLowerCase().contains(q);
    }).toList();
  }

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
                title: 'Purchase Order',
                subtitle: isLoading ? 'Loading…' : '${orders.length} purchase orders',
                leadingIcon: Icons.local_shipping_rounded,
                actions: [
                  HeaderActionButton(
                    icon: Icons.shopping_cart_outlined,
                    tooltip: 'Cart',
                    badgeCount: cart.count,
                    onTap: openCart,
                  ),
                  HeaderActionButton(
                    icon: Icons.add_rounded,
                    tooltip: 'New PO',
                    filled: true,
                    onTap: openNewPo,
                  ),
                  const AccountButton(),
                ],
                bottom: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const PurchaseSegmentToggle(),
                    AppSpacing.gapSm,
                    AppSearchField(
                      controller: searchController,
                      hint: 'Search PO no, vendor',
                      onChanged: (_) => setState(() {}),
                      onClear: () => setState(searchController.clear),
                    ),
                  ],
                ),
              ),
              if (!cart.isEmpty) _DraftCartBanner(cart: cart, onTap: openCart),
              AppSpacing.gapSm,
              ChoiceChipBar<PoFilter>(
                selected: filter,
                onSelected: (f) => setState(() => filter = f),
                options: [
                  ChipOption(value: PoFilter.all, label: 'All', count: orders.length),
                  ChipOption(value: PoFilter.open, label: 'Open', count: _count(PoFilter.open)),
                  ChipOption(value: PoFilter.draft, label: 'Draft', count: _count(PoFilter.draft)),
                  ChipOption(value: PoFilter.closed, label: 'Closed', count: _count(PoFilter.closed)),
                ],
              ),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () =>
                      Future.delayed(const Duration(milliseconds: 200), callEvent),
                  child: listContent(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget listContent() {
    if (isLoading) return const BillingListSkeleton();
    if (isError) {
      return ScrollableStateView(
        icon: Icons.cloud_off_rounded,
        iconColor: AppColors.error,
        title: 'Couldn\'t load purchase orders',
        message: errorMessage,
        actionLabel: 'Try again',
        onAction: callEvent,
      );
    }
    final list = visible;
    if (list.isEmpty) {
      return ScrollableStateView(
        icon: Icons.local_shipping_outlined,
        title: orders.isEmpty ? 'No purchase orders yet' : 'No purchase orders found',
        message: orders.isEmpty
            ? 'Tap “+” to pick items below their min level and raise a PO.'
            : 'Try a different search or filter.',
        actionLabel: orders.isEmpty ? 'New PO' : null,
        onAction: orders.isEmpty ? openNewPo : null,
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.bottomNavSpace,
      ),
      itemCount: list.length,
      separatorBuilder: (_, _) => AppSpacing.gapSm,
      itemBuilder: (context, i) => PoCard(order: list[i], onTap: () => openDetail(list[i])),
    );
  }
}

/// "Draft cart · 5 items · ₹12,400   Continue ›" – the cart is the PO draft.
class _DraftCartBanner extends StatelessWidget {
  final PoCartStore cart;
  final VoidCallback onTap;

  const _DraftCartBanner({required this.cart, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
      child: Material(
        color: AppColors.accentLight,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            child: Row(
              children: [
                const Icon(Icons.edit_note_rounded, color: AppColors.primary),
                AppSpacing.gapXs,
                Expanded(
                  child: Text(
                    'Draft cart · ${cart.count} item${cart.count == 1 ? '' : 's'} · '
                    '${Money.format(cart.total)}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const Text(
                  'Continue',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
