import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pos_billing/components/animation_components/animated_entry.dart';
import 'package:pos_billing/components/billing/billing_sheet.dart';
import 'package:pos_billing/components/billing/qty_stepper.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/info_chip.dart';
import 'package:pos_billing/components/dropdown_components/column_selector_dropdown.dart';
import 'package:pos_billing/components/qr_scanner_screen.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/bill_row.dart';
import 'package:pos_billing/models/billing/billing_lookup_models.dart';
import 'package:pos_billing/repository/bill_row_builder.dart';
import 'package:pos_billing/repository/billing_repository.dart';

/// Search an item → choose quantity, discount and batch → returns the new bill rows.
///
/// Batch: "Auto" asks the warehouse's allocation strategy (FEFO) and, when the first batch
/// can't cover the quantity, splits the quantity across batches (one row each) – the same as the
/// web billing screen. A manually picked batch is added exactly as picked.
class ItemPickerSheet extends StatefulWidget {
  final Set<String> itemIdsOnBill;

  /// Opens straight on this item's details (e.g. an alternative picked from Alternatives).
  final ItemSearchModel? initialItem;

  /// Opens the camera scanner as soon as the sheet appears.
  final bool startWithScan;

  const ItemPickerSheet({
    super.key,
    required this.itemIdsOnBill,
    this.initialItem,
    this.startWithScan = false,
  });

  static Future<List<BillRow>?> show(
    BuildContext context, {
    required Set<String> itemIdsOnBill,
    ItemSearchModel? initialItem,
    bool startWithScan = false,
  }) {
    return BillingSheet.show<List<BillRow>>(
      context,
      builder: (_) => ItemPickerSheet(
        itemIdsOnBill: itemIdsOnBill,
        initialItem: initialItem,
        startWithScan: startWithScan,
      ),
    );
  }

  @override
  State<ItemPickerSheet> createState() => _ItemPickerSheetState();
}

class _ItemPickerSheetState extends State<ItemPickerSheet> {
  final repo = BillingRepository.instance;
  final TextEditingController searchController = TextEditingController();
  final TextEditingController discountController = TextEditingController();
  final TextEditingController barcodeController = TextEditingController();
  bool barcodeLoading = false;
  String? barcodeMiss; // last code that matched no item
  Timer? barcodeDebounce;
  int barcodeSeq = 0;
  Timer? debounce;
  int searchSeq = 0;

  // list – every item (nothing typed) or search results (Name or Code), paged from the server
  static const int pageSize = 20;
  ItemSearchField searchField = ItemSearchField.name;
  List<ItemSearchModel> results = [];
  String listTerm = ''; // what [results] holds: '' = all items, else the search text
  String requestedTerm = ''; // term of the first-page request in flight
  bool listLoaded = false;
  bool searching = true; // first page loading (the all-items list loads on open)
  bool loadingMore = false; // next page loading
  bool hasMore = false;
  String? searchError;

  // selected item
  ItemSearchModel? item;
  ItemSearchModel? itemDetail;
  String mfgName = '';
  String uomName = '';
  List<StockQuantModel>?
  quants; // GET /inventory/quants – null while loading / on failure
  bool stockLoading = false;
  String? checkingStockId; // item whose stock is being checked before it opens
  List<BatchOptionModel> batches =
      []; // GET /inventory/transfers/items/:id/batches
  bool batchesLoading = false;
  String? manualBatchId; // null = auto pick (earliest expiry)
  final TextEditingController qtyController = TextEditingController(text: '1');
  bool adding = false;

  double get qty => double.tryParse(qtyController.text.trim()) ?? 0.0;

  /// Available Qty = quantity − reserved, summed over every batch (or just the picked batch).
  double? get availQty {
    final q = quants;
    if (q == null) return null;
    final rows = manualBatchId == null
        ? q
        : q.where((x) => x.batchId == manualBatchId);
    return rows.fold<double>(0, (s, x) => s + x.available);
  }

  BatchOptionModel? get selectedBatch {
    for (final b in batches) {
      if (b.id == manualBatchId) return b;
    }
    return null;
  }

  /// Auto pick takes the earliest-expiring batch that has stock.
  BatchOptionModel? get autoBatch {
    final q = quants ?? const <StockQuantModel>[];
    final withStock = q
        .where((x) => x.available > 0)
        .map((x) => x.batchId)
        .toSet();
    for (final b in batches) {
      if (b.isExpired) continue;
      if (q.isEmpty || withStock.contains(b.id)) return b;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    // the all-items list loads straight away, so there's something to pick before typing
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) runSearch('');
    });
    final initial = widget.initialItem;
    if (initial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) pickItem(initial);
      });
    } else if (widget.startWithScan) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) scanBarcode();
      });
    }
  }

  @override
  void dispose() {
    debounce?.cancel();
    barcodeDebounce?.cancel();
    searchController.dispose();
    discountController.dispose();
    barcodeController.dispose();
    qtyController.dispose();
    super.dispose();
  }

  ///****************************************************
  /// Search

  /// Under 2 characters the list shows every item; from 2 on it shows search results.
  static String termFor(String value) {
    final q = value.trim();
    return q.length < 2 ? '' : q;
  }

  void onSearchChanged(String value) {
    debounce?.cancel();
    final term = termFor(value);
    if (!searching && listLoaded && searchError == null && term == listTerm) {
      searchSeq++; // drop a pending request for another term – the list already shows this one
      setState(() {});
      return;
    }
    if (searching && term == requestedTerm) return; // already on its way
    setState(() => searching = true);
    if (term.isEmpty) {
      runSearch(''); // back to all items – no need to wait for more typing
    } else {
      debounce = Timer(const Duration(milliseconds: 350), () => runSearch(term));
    }
  }

  /// Name ↔ Code switched → search the same text again by the new field.
  void onSearchFieldChanged(ItemSearchField field) {
    if (field == searchField) return;
    setState(() => searchField = field);
    if (termFor(searchController.text).isNotEmpty) {
      listLoaded = false; // same text, different field → fetch again
      onSearchChanged(searchController.text);
    }
  }

  /// First page of the all-items list ([term] empty) or of a search.
  Future<void> runSearch(String term) async {
    final id = ++searchSeq;
    requestedTerm = term;
    setState(() {
      searching = true;
      loadingMore = false;
      searchError = null;
    });
    try {
      final page = await repo.searchItemsPage(
        field: searchField,
        term: term,
        limit: pageSize,
        offset: 0,
      );
      if (!mounted || id != searchSeq) return; // a newer request started
      setState(() {
        results = page;
        listTerm = term;
        listLoaded = true;
        hasMore = page.length >= pageSize;
        searching = false;
      });
    } catch (_) {
      if (!mounted || id != searchSeq) return;
      setState(() {
        results = [];
        listTerm = term;
        listLoaded = false;
        hasMore = false;
        searching = false;
        searchError = term.isEmpty
            ? "Couldn't load items. Check the connection and try again."
            : "Couldn't search items. Check the connection and try again.";
      });
    }
  }

  /// Next page of whatever the list shows (scrolled near the end).
  Future<void> loadMoreResults() async {
    if (searching || loadingMore || !hasMore || !listLoaded) return;
    final term = listTerm;
    final id = searchSeq;
    setState(() => loadingMore = true);
    try {
      final page = await repo.searchItemsPage(
        field: searchField,
        term: term,
        limit: pageSize,
        offset: results.length,
      );
      if (!mounted || id != searchSeq) return;
      setState(() {
        final seen = results.map((e) => e.id).toSet();
        results = [...results, ...page.where((e) => seen.add(e.id))];
        hasMore = page.length >= pageSize;
        loadingMore = false;
      });
    } catch (_) {
      if (!mounted || id != searchSeq) return;
      setState(() => loadingMore = false); // scrolling again retries
    }
  }

  ///****************************************************
  /// Barcode (typed, handheld scanner + Enter, or camera)

  Future<void> scanBarcode() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final code = await QRScannerScreen.scan(context);
    if (!mounted || code == null || code.trim().isEmpty) return;
    barcodeController.text = code.trim();
    await lookupBarcode(code);
  }

  /// Live search: looks the barcode up 500 ms after the cashier (or a handheld scanner) stops typing.
  void onBarcodeChanged(String value) {
    barcodeDebounce?.cancel();
    final code = value.trim();
    if (code.length < 3) {
      barcodeSeq++; // drop any lookup still in flight
      setState(() {
        barcodeLoading = false;
        barcodeMiss = null;
      });
      return;
    }
    setState(() {
      barcodeLoading = true;
      barcodeMiss = null;
    });
    barcodeDebounce = Timer(
      const Duration(milliseconds: 500),
      () => lookupBarcode(code, live: true),
    );
  }

  /// GET /items/barcode/:code, falling back to an exact item-code match (labels printed with the
  /// item code scan as that code) – then opens the item with quantity 1, like the web.
  /// [live] lookups (while typing) show a quiet "no match" hint instead of an error toast.
  Future<void> lookupBarcode(String raw, {bool live = false}) async {
    barcodeDebounce?.cancel();
    final code = raw.trim();
    if (code.isEmpty) return;
    final id = ++barcodeSeq;
    setState(() {
      barcodeLoading = true;
      barcodeMiss = null;
    });
    ItemSearchModel? found;
    try {
      found = await repo.itemByBarcode(code);
    } catch (_) {
      found = null;
    }
    if (!mounted || id != barcodeSeq)
      return; // text changed since – a newer lookup owns the UI
    if (found == null) {
      setState(() {
        barcodeLoading = false;
        barcodeMiss = code;
      });
      if (!live) {
        HapticFeedback.heavyImpact();
        AppToast.error(
          context,
          'Check the number or search by name below.',
          title: 'No item for barcode $code',
        );
      }
      return;
    }
    setState(() {
      barcodeLoading = false;
      barcodeMiss = null;
    });
    barcodeController.clear();
    HapticFeedback.selectionClick();
    pickItem(found);
  }

  ///****************************************************
  /// Pick

  /// Checks stock first – an item with 0 available qty can't be selected.
  Future<void> pickItem(ItemSearchModel picked) async {
    if (checkingStockId != null) return; // a check is already running
    if (widget.itemIdsOnBill.contains(picked.id)) {
      AppToast.warning(
        context,
        'Change its quantity on the bill instead of adding it again.',
        title: '${picked.displayName} is already on this bill',
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => checkingStockId = picked.id);
    List<StockQuantModel>? stock;
    try {
      stock = await repo.quants(picked.id);
    } catch (_) {
      stock = null; // lookup failed – open the item anyway, add-to-bill checks again
    }
    if (!mounted) return;
    setState(() => checkingStockId = null);
    if (stock != null) {
      final available = stock.fold<double>(0, (s, q) => s + q.available);
      if (available <= 0) {
        HapticFeedback.heavyImpact();
        AppToast.warning(
          context,
          'Available qty is 0, so it can\'t be selected.',
          title: '${picked.displayName} is out of stock',
        );
        return;
      }
    }
    _openItem(picked, stock);
  }

  void _openItem(ItemSearchModel picked, List<StockQuantModel>? stock) {
    setState(() {
      item = picked;
      itemDetail = null;
      mfgName = picked.mfgBy;
      uomName = picked.uomName;
      quants = stock;
      stockLoading = stock == null;
      batches = [];
      batchesLoading = true;
      manualBatchId = null;
      qtyController.text = '1';
      discountController.clear();
    });

    if (stock == null) {
      // first lookup failed – try once more for the detail view
      repo
          .quants(picked.id)
          .then<List<StockQuantModel>?>((v) => v)
          .catchError((Object _) => null)
          .then((v) {
            if (mounted && item?.id == picked.id) {
              setState(() {
                quants = v;
                stockLoading = false;
              });
            }
          });
    }
    if (uomName.isEmpty && picked.baseUomId.isNotEmpty) {
      repo.uomNames().then((names) {
        if (mounted && item?.id == picked.id)
          setState(() => uomName = names[picked.baseUomId] ?? '');
      });
    }
    repo.itemBatches(picked.id).then((v) {
      if (mounted && item?.id == picked.id) {
        setState(() {
          batches = v;
          batchesLoading = false;
        });
      }
    });
    // search hits don't always carry schedule / unit group / manufacturer – backfill from the item master
    repo.item(picked.id).then((d) async {
      if (!mounted || item?.id != picked.id) return;
      final mfgId = picked.manufacturerId.isNotEmpty
          ? picked.manufacturerId
          : (d?.manufacturerId ?? '');
      final name = await repo.manufacturerName(mfgId);
      if (!mounted || item?.id != picked.id) return;
      setState(() {
        itemDetail = d;
        if (uomName.isEmpty) uomName = d?.uomName ?? '';
        if (name.isNotEmpty) mfgName = name;
        if (mfgName.isEmpty) mfgName = d?.mfgBy ?? '';
      });
    });
  }

  void backToSearch() => setState(() => item = null);

  ///****************************************************
  /// Add to bill

  Future<void> addToBill() async {
    final it = item;
    if (it == null || adding) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (qty <= 0) {
      AppToast.error(context, 'Enter a quantity');
      return;
    }
    final avail = availQty;
    if (avail != null && qty > avail) {
      AppToast.error(
        context,
        'Only ${Money.qty(avail)} available${manualBatchId == null ? '' : ' in this batch'}.',
        title: 'Not enough stock',
      );
      return;
    }
    setState(() => adding = true);
    try {
      final discount = double.tryParse(discountController.text.trim()) ?? 0.0;
      final builder = BillRowBuilder();
      final built = manualBatchId != null
          ? await builder.manual(
              it,
              manualBatchId!,
              qty,
              discount: discount,
              batches: batches,
            )
          : await builder.auto(it, qty, discount: discount, batches: batches);
      if (!mounted) return;
      if (built.isSplit) {
        AppToast.info(
          context,
          built.shortBy > 0
              ? 'Split across ${built.rows.length} batches covering ${Money.qty(qty - built.shortBy)} of ${Money.qty(qty)} – ${Money.qty(built.shortBy)} short of stock.'
              : 'Quantity split across ${built.rows.length} batches (earliest expiry first).',
          title: 'Multiple batches',
        );
      } else if (built.shortBy > 0) {
        AppToast.warning(
          context,
          'Only ${Money.qty(qty - built.shortBy)} of ${Money.qty(qty)} in stock – reduce quantity or pick another batch.',
          title: 'Low stock',
        );
      }
      HapticFeedback.lightImpact();
      Navigator.pop(context, built.rows);
    } on ApiException catch (e) {
      if (mounted)
        AppToast.error(context, e.message, title: "Couldn't add item");
    } catch (e) {
      if (mounted)
        AppToast.error(context, 'Something went wrong while adding the item.');
    } finally {
      if (mounted) setState(() => adding = false);
    }
  }

  ///****************************************************
  /// UI

  @override
  Widget build(BuildContext context) {
    final picked = item;
    return PopScope(
      canPop: picked == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) backToSearch();
      },
      child: BillingSheet(
        title: picked == null ? 'Add item' : 'Item details',
        footer: picked == null
            ? null
            : AppPrimaryButton(
                label: 'Add to bill',
                icon: Icons.add_shopping_cart_rounded,
                isLoading: adding,
                onPressed: (availQty != null && availQty! <= 0)
                    ? null
                    : addToBill,
              ),
        child: picked == null
            ? searchView()
            : AnimatedEntry(
                key: ValueKey(picked.id),
                direction: AnimationDirection.right,
                duration: const Duration(milliseconds: 350),
                offset: 0.2,
                child: detailView(picked),
              ),
      ),
    );
  }

  Widget searchView() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: barcodeField(),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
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
                      ? 'Search medicine name'
                      : 'Search item code',
                  autofocus: true,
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
        SizedBox(
          height: 3,
          child: searching
              ? const LinearProgressIndicator(
                  minHeight: 2,
                  color: AppColors.primary,
                  backgroundColor: Colors.transparent,
                )
              : null,
        ),
        Expanded(child: resultsList()),
      ],
    );
  }

  Widget barcodeField() {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      borderSide: BorderSide(color: c, width: w),
    );
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: AppSpacing.fieldHeight,
            child: TextField(
              controller: barcodeController,
              onChanged: onBarcodeChanged,
              cursorColor: AppColors.inputCursor,
              textAlignVertical: TextAlignVertical.center,
              textInputAction: TextInputAction.search,
              keyboardType: TextInputType
                  .visiblePassword, // no autocorrect / suggestions mangling codes
              autocorrect: false,
              enableSuggestions: false,
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              onSubmitted: lookupBarcode,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.inputText,
                letterSpacing: 0.6,
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Enter or scan barcode',
                hintStyle: const TextStyle(
                  color: AppColors.inputHint,
                  fontSize: 14,
                  letterSpacing: 0,
                ),
                prefixIcon: const Icon(
                  Icons.qr_code_rounded,
                  color: AppColors.inputPrefixIcon,
                  size: 20,
                ),
                suffixIcon: barcodeLoading
                    ? const Padding(
                        padding: EdgeInsets.all(13),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        ),
                      )
                    : ValueListenableBuilder<TextEditingValue>(
                        valueListenable: barcodeController,
                        builder: (_, value, _) => value.text.isEmpty
                            ? const SizedBox.shrink()
                            : IconButton(
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: AppColors.inputSuffixIcon,
                                ),
                                onPressed: () {
                                  barcodeController.clear();
                                  onBarcodeChanged('');
                                },
                              ),
                      ),
                filled: true,
                fillColor: AppColors.inputFillFocused,
                contentPadding: EdgeInsets.zero,
                border: border(AppColors.inputBorder),
                enabledBorder: border(AppColors.inputBorder),
                disabledBorder: border(AppColors.inputBorder),
                focusedBorder: border(AppColors.inputBorderFocused, 1.4),
              ),
            ),
          ),
        ),
        AppSpacing.gapXs,
        Material(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: InkWell(
            onTap: scanBarcode,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: const SizedBox(
              width: AppSpacing.fieldHeight,
              height: AppSpacing.fieldHeight,
              child: Icon(
                Icons.qr_code_scanner_rounded,
                color: AppColors.iconOnPrimary,
                size: 22,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget resultsList() {
    final q = searchController.text.trim();
    final code = barcodeController.text.trim();
    if (q.length < 2 && code.isNotEmpty) {
      if (barcodeMiss != null && barcodeMiss == code) {
        return SheetHint(
          icon: Icons.qr_code_2_rounded,
          title: 'No item for barcode $code',
          message: 'Check the number, scan again or search by name below.',
        );
      }
      return SheetHint(
        icon: Icons.qr_code_scanner_rounded,
        title: barcodeLoading
            ? 'Looking up barcode…'
            : 'Keep typing the barcode',
        message: barcodeLoading
            ? code
            : 'The item opens as soon as the barcode matches.',
      );
    }
    if (searching && results.isEmpty) {
      return const SheetHint(
        icon: Icons.medication_outlined,
        title: 'Loading items…',
        message: 'Type 2 or more letters to search.',
      );
    }
    if (!searching && searchError != null) {
      return SheetHint(
        icon: Icons.cloud_off_rounded,
        title: listTerm.isEmpty ? "Couldn't load items" : "Couldn't search",
        message: searchError!,
      );
    }
    if (!searching && results.isEmpty && listTerm.isEmpty) {
      return const SheetHint(
        icon: Icons.medication_outlined,
        title: 'No items yet',
        message: 'Items added to the item master show up here.',
      );
    }
    if (!searching && results.isEmpty) {
      return SheetHint(
        icon: Icons.search_off_rounded,
        title: 'No items found',
        message: searchField == ItemSearchField.name
            ? 'Check the spelling or search by Code instead.'
            : 'Check the code or search by Name instead.',
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.pixels >= n.metrics.maxScrollExtent - 200) {
          loadMoreResults();
        }
        return false;
      },
      child: ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: results.length + (loadingMore ? 1 : 0),
      separatorBuilder: (_, _) => AppSpacing.gapXs,
      itemBuilder: (context, i) {
        if (i >= results.length) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.sm),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
            ),
          );
        }
        final r = results[i];
        final onBill = widget.itemIdsOnBill.contains(r.id);
        return Material(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: InkWell(
            onTap: () => pickItem(r),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: Ink(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.navyLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.medication_rounded,
                      size: 20,
                      color: AppColors.primary,
                    ),
                  ),
                  AppSpacing.gapSm,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.displayName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            r.itemCode,
                            if (r.genericName.isNotEmpty) r.genericName,
                          ].join('  ·  '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.inputHint,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.gapXs,
                  checkingStockId == r.id
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        )
                      : onBill
                      ? const InfoChip(
                          label: 'On bill',
                          icon: Icons.check_rounded,
                          style: InfoChipStyle.primary,
                        )
                      : Text(
                          r.unitPrice > 0 ? Money.format(r.unitPrice) : '',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                ],
              ),
            ),
          ),
        );
      },
      ),
    );
  }

  /// Same fields as the web entry strip:
  /// Item Code · Item Name · Batch Number · Expiry Date · UOM · Available Qty · Qty · Discount (%)
  Widget detailView(ItemSearchModel it) {
    final avail = availQty;
    final noStock = avail != null && avail <= 0;
    final discount = double.tryParse(discountController.text.trim()) ?? 0.0;
    final est = BillingCalc.lineAmounts(
      qty: qty,
      price: it.unitPrice,
      discountPercentage: discount,
      gstPercentage: 0,
    );
    final batch = manualBatchId == null ? autoBatch : selectedBatch;
    final code = it.itemCode.isNotEmpty
        ? it.itemCode
        : (itemDetail?.itemCode ?? '');
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: adding ? null : backToSearch,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              padding: EdgeInsets.zero,
            ),
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: const Text(
              'Change item',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        Container(
          padding: AppSpacing.card,
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Item Code | UOM
              Row(
                children: [
                  Expanded(
                    child: _ReadOnlyField(label: 'Item Code', value: code),
                  ),
                  AppSpacing.gapSm,
                  Expanded(
                    child: _ReadOnlyField(
                      label: 'UOM',
                      value: uomName,
                      loading: uomName.isEmpty && itemDetail == null,
                    ),
                  ),
                ],
              ),
              AppSpacing.gapSm,
              // Item Name
              _ReadOnlyField(
                label: 'Item Name',
                value: it.displayName,
                maxLines: 2,
                strong: true,
              ),
              if (mfgName.isNotEmpty || it.genericName.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  [
                    if (it.genericName.isNotEmpty) it.genericName,
                    if (mfgName.isNotEmpty) mfgName,
                  ].join('  ·  '),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.iconDefault,
                  ),
                ),
              ],
              AppSpacing.gapSm,
              // Batch Number | Expiry Date
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _batchField()),
                  AppSpacing.gapSm,
                  Expanded(
                    child: _ReadOnlyField(
                      label: 'Expiry Date',
                      value: batch?.expiryDate == null
                          ? ''
                          : BillDateFormat.date(batch!.expiryDate),
                      hint: batchesLoading ? '' : 'Expiry date',
                      loading: batchesLoading,
                      valueColor: batch != null && batch.isExpired
                          ? AppColors.error
                          : null,
                    ),
                  ),
                ],
              ),
              AppSpacing.gapSm,
              // Available Qty | Qty
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _ReadOnlyField(
                      label: 'Available Qty',
                      value: avail == null
                          ? (stockLoading ? '' : '—')
                          : Money.qty(avail),
                      loading: stockLoading,
                      valueColor: avail == null
                          ? null
                          : (avail <= 0 ? AppColors.error : AppColors.success),
                    ),
                  ),
                  AppSpacing.gapSm,
                  Expanded(
                    child: _FieldBox(
                      label: 'Qty',
                      child: _numberField(
                        controller: qtyController,
                        hint: 'Qty',
                        enabled: !noStock && !adding,
                        allow: RegExp(r'^\d*\.?\d{0,3}'),
                        error: avail != null && qty > avail,
                      ),
                    ),
                  ),
                ],
              ),
              AppSpacing.gapSm,
              // Discount (%) | Price
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _FieldBox(
                      label: 'Discount (%)',
                      child: _numberField(
                        controller: discountController,
                        hint: 'Disc',
                        enabled: !adding,
                        allow: RegExp(r'^\d{0,2}(\.\d{0,2})?'),
                      ),
                    ),
                  ),
                /*  AppSpacing.gapSm,
                  Expanded(
                    child: _ReadOnlyField(
                      label: 'Price',
                      value: it.unitPrice > 0 ? Money.format(it.unitPrice) : '',
                    ),
                  ),*/
                ],
              ),
              if (avail != null && qty > avail) ...[
                const SizedBox(height: 6),
                Text(
                  'Only ${Money.qty(avail)} available${manualBatchId == null ? '' : ' in this batch'}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        AppSpacing.gapSm,
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            if (it.hsnCode.isNotEmpty) InfoChip(label: 'HSN ${it.hsnCode}'),
            if ((itemDetail?.schedule ?? '').isNotEmpty)
              InfoChip(
                label: 'Sch ${itemDetail!.schedule}',
                style: InfoChipStyle.tertiary,
              ),
            if (manualBatchId == null)
              const InfoChip(
                label: 'Auto batch: earliest expiry, splits if needed',
                icon: Icons.auto_awesome_rounded,
                style: InfoChipStyle.primary,
              ),
          ],
        ),
        AppSpacing.gapSm,
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs + 2,
          ),
          decoration: BoxDecoration(
            color: AppColors.accentLight,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: AppColors.primary,
              ),
              AppSpacing.gapXs,
              const Expanded(
                child: Text(
                  'Estimate – final price comes from the price list',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.accentDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              /* Text(Money.format(est.total),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.accentDark)),*/
            ],
          ),
        ),
      ],
    );
  }

  /// Batch Number – dropdown of the item's batches (with expiry); "Auto" = earliest expiry.
  Widget _batchField() {
    return _FieldBox(
      label: 'Batch Number',
      child: DropdownButtonFormField<String>(
        key: ValueKey('batch-${item?.id}-${batches.length}'),
        initialValue: manualBatchId ?? '',
        isExpanded: true,
        onChanged: adding || batchesLoading
            ? null
            : (v) => setState(
                () => manualBatchId = (v == null || v.isEmpty) ? null : v,
              ),
        icon: batchesLoading
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  color: AppColors.primary,
                ),
              )
            : const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppColors.iconDefault,
              ),
        dropdownColor: AppColors.dropdownBackground,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        menuMaxHeight: 360,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
        decoration: _boxDecoration(),
        selectedItemBuilder: (_) => [
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('Auto', maxLines: 1),
          ),
          for (final b in batches)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                b.batchNumber.isEmpty ? 'Batch' : b.batchNumber,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        items: [
          const DropdownMenuItem<String>(
            value: '',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Auto',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  'Earliest expiry first',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.iconDefault,
                  ),
                ),
              ],
            ),
          ),
          for (final b in batches)
            DropdownMenuItem<String>(
              value: b.id,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    b.batchNumber.isEmpty ? 'Batch' : b.batchNumber,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: b.isExpired
                          ? AppColors.error
                          : AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    [
                      if (b.isExpired) 'Expired',
                      'Exp ${BillDateFormat.date(b.expiryDate)}',
                      if (quants != null)
                        '${Money.qty(quants!.where((q) => q.batchId == b.id).fold<double>(0, (s, q) => s + q.available))} avail',
                    ].join('  ·  '),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: b.isExpired
                          ? AppColors.error
                          : AppColors.iconDefault,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _numberField({
    required TextEditingController controller,
    required String hint,
    required bool enabled,
    required RegExp allow,
    bool error = false,
  }) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(allow)],
      onChanged: (_) => setState(() {}),
      cursorColor: AppColors.inputCursor,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
      decoration: _boxDecoration(hint: hint, error: error),
    );
  }

  static InputDecoration _boxDecoration({String? hint, bool error = false}) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      isDense: true,
      hintText: hint,
      hintStyle: const TextStyle(
        color: AppColors.inputHint,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      filled: true,
      fillColor: AppColors.cardBackground,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 13,
      ),
      border: border(AppColors.inputBorderEnabled),
      enabledBorder: border(
        error ? AppColors.inputBorderError : AppColors.inputBorderEnabled,
      ),
      disabledBorder: border(AppColors.inputBorder),
      focusedBorder: border(
        error ? AppColors.inputBorderError : AppColors.inputBorderFocused,
        1.4,
      ),
    );
  }
}

/// Caption above a field (same as the web labels).
class _FieldBox extends StatelessWidget {
  final String label;
  final Widget child;

  const _FieldBox({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppColors.inputLabel,
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

/// Greyed, read-only box (Expiry Date, UOM, Available Qty …).
class _ReadOnlyField extends StatelessWidget {
  final String label;
  final String value;
  final String hint;
  final bool loading;
  final int maxLines;
  final bool strong;
  final Color? valueColor;

  const _ReadOnlyField({
    required this.label,
    required this.value,
    this.hint = '—',
    this.loading = false,
    this.maxLines = 1,
    this.strong = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final empty = value.trim().isEmpty;
    return _FieldBox(
      label: label,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 46),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color: AppColors.inputFillDisabled,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.inputBorder),
        ),
        child: loading
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  color: AppColors.primary,
                ),
              )
            : Text(
                empty ? hint : value,
                maxLines: maxLines,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: strong ? 15 : 14,
                  fontWeight: empty
                      ? FontWeight.w500
                      : (strong ? FontWeight.w700 : FontWeight.w600),
                  color: empty
                      ? AppColors.inputHint
                      : (valueColor ??
                            (strong
                                ? AppColors.textPrimary
                                : AppColors.iconDefault)),
                ),
              ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: AppColors.inputLabel,
    ),
  );
}
