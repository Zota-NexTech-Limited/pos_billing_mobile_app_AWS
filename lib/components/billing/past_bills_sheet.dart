import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pos_billing/components/billing/billing_sheet.dart';
import 'package:pos_billing/components/billing/status_pill.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/bill_row.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';
import 'package:pos_billing/repository/bill_row_builder.dart';
import 'package:pos_billing/repository/billing_repository.dart';

/// What Past Bills hands back: new rows for the current bill + notes for anything skipped.
class PastBillsResult {
  final List<BillRow> rows;
  final List<String> skipped;
  final List<String> short;

  const PastBillsResult({
    required this.rows,
    required this.skipped,
    required this.short,
  });
}

/// Past Bills (web "P"): look up earlier bills by customer / phone / invoice / dates, open one,
/// tick its lines and add them to the current bill. Each item is re-added with today's stock
/// (FEFO batches, split if needed) – one line per item.
class PastBillsSheet extends StatefulWidget {
  final String customerId;
  final String customerName;
  final String customerPhone;
  final Set<String> itemIdsOnBill;

  const PastBillsSheet({
    super.key,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.itemIdsOnBill,
  });

  static Future<PastBillsResult?> show(
    BuildContext context, {
    required String customerId,
    required String customerName,
    required String customerPhone,
    required Set<String> itemIdsOnBill,
  }) {
    return BillingSheet.show<PastBillsResult>(
      context,
      builder: (_) => PastBillsSheet(
        customerId: customerId,
        customerName: customerName,
        customerPhone: customerPhone,
        itemIdsOnBill: itemIdsOnBill,
      ),
    );
  }

  @override
  State<PastBillsSheet> createState() => _PastBillsSheetState();
}

class _PastBillsSheetState extends State<PastBillsSheet> {
  static const int pageSize = 20;
  final repo = BillingRepository.instance;

  late final TextEditingController phoneController = TextEditingController(
    text: widget.customerPhone,
  );
  final TextEditingController invoiceController = TextEditingController();
  DateTimeRange? range;
  late bool onlyCustomer = widget.customerId.isNotEmpty;

  List<PosSaleModel> bills = [];
  int? total;
  bool loading = false;
  bool loadingMore = false;
  String? error;

  // detail
  SaleDetailModel? detail;
  bool detailLoading = false;
  final Set<int> selected = {};
  bool adding = false;

  @override
  void initState() {
    super.initState();
    search();
  }

  @override
  void dispose() {
    phoneController.dispose();
    invoiceController.dispose();
    super.dispose();
  }

  Map<String, String> get filters => {
    if (onlyCustomer && widget.customerId.isNotEmpty)
      'customer_party_id': widget.customerId,
    if (phoneController.text.trim().isNotEmpty)
      'customer_phone': phoneController.text.trim(),
    if (invoiceController.text.trim().isNotEmpty)
      'invoice_number': invoiceController.text.trim(),
    if (range != null) 'from_date': BillDateFormat.api(range!.start),
    if (range != null) 'to_date': BillDateFormat.api(range!.end),
  };

  Future<void> search({bool more = false}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      if (more) {
        loadingMore = true;
      } else {
        loading = true;
        error = null;
      }
    });
    try {
      final page = await repo.fetchSales(
        limit: pageSize,
        offset: more ? bills.length : 0,
        filters: filters,
      );
      if (!mounted) return;
      setState(() {
        bills = more ? [...bills, ...page.items] : page.items;
        total = page.total;
        if (!more && page.items.length < pageSize) total ??= page.items.length;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Failed to load past bills');
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
          loadingMore = false;
        });
      }
    }
  }

  bool get hasMore => total == null
      ? bills.length % pageSize == 0 && bills.isNotEmpty
      : bills.length < total!;

  Future<void> pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      initialDateRange: range,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            primary: AppColors.primary,
            onPrimary: AppColors.textOnPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() => range = picked);
      search();
    }
  }

  Future<void> openBill(PosSaleModel b) async {
    setState(() {
      detailLoading = true;
      detail = null;
      selected.clear();
    });
    try {
      final d = await repo.loadSaleDetail(b.id);
      if (!mounted) return;
      setState(() => detail = d);
    } catch (_) {
      if (mounted) AppToast.error(context, 'Failed to load bill details');
    } finally {
      if (mounted) setState(() => detailLoading = false);
    }
  }

  /// One request per item for the combined quantity – today's batches are picked again.
  Future<void> addSelected() async {
    final d = detail;
    if (d == null || selected.isEmpty || adding) return;
    final lines = d.paidLines;
    final qtyByItem = <String, double>{};
    final lineByItem = <String, PosSaleLineModel>{};
    for (final i in selected) {
      final l = lines[i];
      qtyByItem[l.itemId] = (qtyByItem[l.itemId] ?? 0) + l.quantity;
      lineByItem.putIfAbsent(l.itemId, () => l);
    }

    final skipped = <String>[];
    final short = <String>[];
    final rows = <BillRow>[];
    setState(() => adding = true);
    final builder = BillRowBuilder();
    for (final entry in qtyByItem.entries) {
      final line = lineByItem[entry.key]!;
      final name = line.displayName;
      if (widget.itemIdsOnBill.contains(entry.key)) {
        skipped.add('$name (already on bill)');
        continue;
      }
      if (entry.value <= 0) {
        skipped.add('$name (no quantity)');
        continue;
      }
      try {
        final item = await repo.item(entry.key);
        if (item == null) throw const ApiException('item not found');
        final built = await builder.auto(item, entry.value);
        rows.addAll(built.rows);
        if (built.shortBy > 0)
          short.add(
            '$name: ${Money.qty(entry.value - built.shortBy)} of ${Money.qty(entry.value)}',
          );
      } on ApiException catch (e) {
        skipped.add('$name (${e.message})');
      } catch (_) {
        skipped.add(name);
      }
    }
    if (!mounted) return;
    setState(() => adding = false);
    HapticFeedback.lightImpact();
    Navigator.pop(
      context,
      PastBillsResult(rows: rows, skipped: skipped, short: short),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = detail;
    final showDetail = d != null || detailLoading;
    return PopScope(
      canPop: !showDetail,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => detail = null);
      },
      child: BillingSheet(
        title: d != null ? d.sale.invoiceNumber : 'Past bills',
        actionLabel: showDetail ? 'Back' : null,
        onAction: showDetail ? () => setState(() => detail = null) : null,
        footer: d == null
            ? null
            : AppPrimaryButton(
                label: selected.isEmpty
                    ? 'Select items to add'
                    : 'Add ${selected.length} ${selected.length == 1 ? 'item' : 'items'} to bill',
                icon: selected.isEmpty ? null : Icons.add_shopping_cart_rounded,
                isLoading: adding,
                onPressed: selected.isEmpty ? null : addSelected,
              ),
        child: showDetail ? detailView() : listView(),
      ),
    );
  }

  ///****************************************************
  /// List

  Widget listView() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _field(
                      phoneController,
                      'Phone',
                      Icons.phone_outlined,
                      number: true,
                    ),
                  ),
                  AppSpacing.gapXs,
                  Expanded(
                    child: _field(
                      invoiceController,
                      'Invoice no',
                      Icons.tag_rounded,
                    ),
                  ),
                ],
              ),
              AppSpacing.gapXs,
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        if (widget.customerId.isNotEmpty)
                          FilterChip(
                            label: Text(
                              widget.customerName.isEmpty
                                  ? 'This customer'
                                  : widget.customerName,
                            ),
                            selected: onlyCustomer,
                            onSelected: (v) {
                              setState(() => onlyCustomer = v);
                              search();
                            },
                            selectedColor: AppColors.accentLight,
                            checkmarkColor: AppColors.primary,
                            side: BorderSide(
                              color: onlyCustomer
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: onlyCustomer
                                  ? AppColors.primary
                                  : AppColors.textPrimary,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        InputChip(
                          avatar: const Icon(
                            Icons.date_range_rounded,
                            size: 16,
                            color: AppColors.primary,
                          ),
                          label: Text(
                            range == null
                                ? 'Any date'
                                : '${BillDateFormat.date(range!.start)} – ${BillDateFormat.date(range!.end)}',
                          ),
                          onPressed: pickRange,
                          onDeleted: range == null
                              ? null
                              : () {
                                  setState(() => range = null);
                                  search();
                                },
                          backgroundColor: AppColors.cardBackground,
                          side: const BorderSide(color: AppColors.border),
                          labelStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.gapXs,
                  AppPrimaryButton(
                    label: 'Search',
                    icon: Icons.search_rounded,
                    expand: false,
                    height: 40,
                    onPressed: () => search(),
                  ),
                ],
              ),
            ],
          ),
        ),
        AppSpacing.gapSm,
        Expanded(child: results()),
      ],
    );
  }

  Widget results() {
    if (loading)
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          strokeWidth: 2.4,
        ),
      );
    if (error != null) {
      return SheetHint(
        icon: Icons.cloud_off_rounded,
        title: "Couldn't load past bills",
        message: error!,
      );
    }
    if (bills.isEmpty) {
      return const SheetHint(
        icon: Icons.receipt_long_outlined,
        title: 'No bills found',
        message: 'Try another phone, invoice or date range.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: bills.length + (hasMore ? 1 : 0),
      separatorBuilder: (_, _) => AppSpacing.gapXs,
      itemBuilder: (context, i) {
        if (i == bills.length) {
          return Center(
            child: loadingMore
                ? const Padding(
                    padding: EdgeInsets.all(AppSpacing.sm),
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    ),
                  )
                : TextButton(
                    onPressed: () => search(more: true),
                    child: const Text(
                      'Load more',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
          );
        }
        final b = bills[i];
        return Material(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: InkWell(
            onTap: () => openBill(b),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: Ink(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.invoiceNumber.isEmpty ? 'Draft' : b.invoiceNumber,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${b.displayCustomer}  ·  ${BillDateFormat.dateTime(b.created)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.iconDefault,
                          ),
                        ),
                        const SizedBox(height: 4),
                        StatusPill.order(b.orderStatus),
                      ],
                    ),
                  ),
                  Text(
                    Money.format(b.totalAmount),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.iconDefault,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  ///****************************************************
  /// Detail – tick lines to add

  Widget detailView() {
    final d = detail;
    if (detailLoading || d == null)
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          strokeWidth: 2.4,
        ),
      );
    final lines = d.paidLines;
    final allSelected = lines.isNotEmpty && selected.length == lines.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.accentLight,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.sale.displayCustomer,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accentDark,
                      ),
                    ),
                    Text(
                      BillDateFormat.dateTime(d.sale.created),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.iconDefault,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                Money.format(d.sale.totalAmount),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        AppSpacing.gapSm,
        Row(
          children: [
            Text(
              '${lines.length} items',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => setState(() {
                if (allSelected) {
                  selected.clear();
                } else {
                  selected
                    ..clear()
                    ..addAll(List.generate(lines.length, (i) => i));
                }
              }),
              child: Text(
                allSelected ? 'Clear all' : 'Select all',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        for (int i = 0; i < lines.length; i++) ...[
          _LineCheckTile(
            line: lines[i],
            selected: selected.contains(i),
            onBill: widget.itemIdsOnBill.contains(lines[i].itemId),
            onTap: () => setState(
              () => selected.contains(i) ? selected.remove(i) : selected.add(i),
            ),
          ),
          AppSpacing.gapXs,
        ],
      ],
    );
  }

  Widget _field(
    TextEditingController c,
    String hint,
    IconData icon, {
    bool number = false,
  }) {
    return SizedBox(
      height: 42,
      child: TextField(
        controller: c,
        keyboardType: number ? TextInputType.phone : TextInputType.text,
        inputFormatters: number
            ? [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ]
            : null,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => search(),
        cursorColor: AppColors.inputCursor,
        style: const TextStyle(fontSize: 13.5),
        decoration: InputDecoration(
          isDense: true,
          hintText: hint,
          hintStyle: const TextStyle(
            color: AppColors.inputHint,
            fontSize: 13.5,
          ),
          prefixIcon: Icon(icon, size: 18, color: AppColors.inputPrefixIcon),
          filled: true,
          fillColor: AppColors.cardBackground,
          contentPadding: EdgeInsets.zero,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
          ),
        ),
      ),
    );
  }
}

class _LineCheckTile extends StatelessWidget {
  final PosSaleLineModel line;
  final bool selected;
  final bool onBill;
  final VoidCallback onTap;

  const _LineCheckTile({
    required this.line,
    required this.selected,
    required this.onBill,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.accentLight : AppColors.cardBackground,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Ink(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                color: selected ? AppColors.primary : AppColors.iconDisabled,
              ),
              AppSpacing.gapSm,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.displayName,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      [
                        'Qty ${Money.qty(line.quantity)}${line.uomName.isEmpty ? '' : ' ${line.uomName}'}',
                        if (line.batchNumber.isNotEmpty)
                          'Batch ${line.batchNumber}',
                        if (onBill) 'already on bill',
                      ].join('  ·  '),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: onBill
                            ? AppColors.warning
                            : AppColors.iconDefault,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                Money.format(line.totalAmount),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
