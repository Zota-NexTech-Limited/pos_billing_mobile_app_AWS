import 'package:flutter/material.dart';
import 'package:pos_billing/components/billing/alternatives_sheet.dart';
import 'package:pos_billing/components/billing/billing_sheet.dart';
import 'package:pos_billing/components/billing/info_grid.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/info_chip.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/billing_lookup_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';

/// Product Details (web "D") – read-only Product Info for an item on the bill: basic info,
/// composition, classification, price & tax, packing, and live stock per batch.
class ProductDetailsSheet extends StatefulWidget {
  final String itemId;

  /// Items on the bill – shown as chips to switch between them.
  final List<AltTarget> itemsOnBill;

  const ProductDetailsSheet({
    super.key,
    required this.itemId,
    this.itemsOnBill = const [],
  });

  static Future<void> show(
    BuildContext context, {
    required String itemId,
    List<AltTarget> itemsOnBill = const [],
  }) {
    return BillingSheet.show<void>(
      context,
      builder: (_) =>
          ProductDetailsSheet(itemId: itemId, itemsOnBill: itemsOnBill),
    );
  }

  @override
  State<ProductDetailsSheet> createState() => _ProductDetailsSheetState();
}

class _StockRow {
  final String batch;
  final DateTime? expiry;
  final String location;
  final double available;
  const _StockRow(this.batch, this.expiry, this.location, this.available);
}

class _ProductDetailsSheetState extends State<ProductDetailsSheet> {
  final repo = BillingRepository.instance;
  late String itemId = widget.itemId;

  bool loading = true;
  String? error;
  Map<String, dynamic> item = {};
  String manufacturer = '';
  String baseUom = '';
  List<CompositionModel> molecules = [];
  List<_StockRow> stock = [];

  static final RegExp _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final id = itemId;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final raw = await repo.itemRaw(id);
      if (raw == null) throw const ApiException("Couldn't load this product");
      final mfgId =
          (raw['manufacturer_id'] ?? raw['manufacturer'])?.toString() ?? '';
      final results = await Future.wait([
        repo.manufacturerName(mfgId),
        repo.compositions(id),
        repo.uomNames(),
        repo.locationPaths(),
        repo.itemBatches(id),
        repo.quants(id).catchError((Object _) => <StockQuantModel>[]),
      ]);
      final uoms = results[2] as Map<String, String>;
      final locations = results[3] as Map<String, String>;
      final batches = results[4] as List<BatchOptionModel>;
      final quants = (results[5] as List<StockQuantModel>)
          .where((q) => q.available > 0)
          .toList();

      final rows = <_StockRow>[];
      for (final q in quants) {
        BatchOptionModel? b;
        for (final x in batches) {
          if (x.id == q.batchId) b = x;
        }
        var number = b?.batchNumber ?? '';
        var expiry = b?.expiryDate;
        if (number.isEmpty && q.batchId.isNotEmpty) {
          final info = await repo.batchInfo(q.batchId);
          number = info?.batchNumber ?? '';
          expiry = info?.expiryDate;
        }
        rows.add(
          _StockRow(number, expiry, locations[q.locationId] ?? '', q.available),
        );
      }
      rows.sort((a, b) {
        if (a.expiry == null) return 1;
        if (b.expiry == null) return -1;
        return a.expiry!.compareTo(b.expiry!);
      });

      if (!mounted || id != itemId) return;
      setState(() {
        item = raw;
        manufacturer = (results[0] as String).isNotEmpty
            ? results[0] as String
            : (raw['mfg_by']?.toString() ?? '');
        molecules = results[1] as List<CompositionModel>;
        baseUom =
            uoms[raw['base_uom_id']?.toString() ?? ''] ??
            (raw['uom_name']?.toString() ?? '');
        stock = rows;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = "Couldn't load this product");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  /// A readable value of [key] – ids, nulls and empty strings show as "—".
  String v(String key) {
    final x = item[key];
    if (x == null) return '';
    if (x is bool) return x ? 'Yes' : 'No';
    final s = x.toString().trim();
    if (s.isEmpty || s == 'null' || _uuid.hasMatch(s)) return '';
    return s;
  }

  String money(String key) {
    final d = BillingCalc.toDoubleOrNull(item[key]);
    return d == null ? '' : Money.format(d);
  }

  String pct(String key) {
    final d = BillingCalc.toDoubleOrNull(item[key]);
    return d == null ? '' : '${Money.qty(d)}%';
  }

  @override
  Widget build(BuildContext context) {
    return BillingSheet(title: 'Product details', child: body());
  }

  Widget body() {
    final chips = widget.itemsOnBill.length > 1
        ? SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              itemCount: widget.itemsOnBill.length,
              separatorBuilder: (_, _) => AppSpacing.gapXs,
              itemBuilder: (_, i) {
                final t = widget.itemsOnBill[i];
                final sel = t.itemId == itemId;
                return ChoiceChip(
                  label: Text(t.label),
                  selected: sel,
                  showCheckmark: false,
                  onSelected: (_) {
                    if (sel) return;
                    setState(() => itemId = t.itemId);
                    load();
                  },
                  selectedColor: AppColors.accentLight,
                  backgroundColor: AppColors.cardBackground,
                  side: BorderSide(
                    color: sel ? AppColors.primary : AppColors.border,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: sel ? AppColors.primary : AppColors.textPrimary,
                  ),
                );
              },
            ),
          )
        : null;

    Widget content;
    if (loading) {
      content = const Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          strokeWidth: 2.4,
        ),
      );
    } else if (error != null) {
      content = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHint(
              icon: Icons.cloud_off_rounded,
              title: "Couldn't load product",
              message: error!,
            ),
            AppPrimaryButton(
              label: 'Try again',
              icon: Icons.refresh_rounded,
              expand: false,
              height: 44,
              onPressed: load,
            ),
          ],
        ),
      );
    } else {
      content = details();
    }

    return Column(
      children: [
        if (chips != null) chips,
        if (chips != null) AppSpacing.gapXs,
        Expanded(child: content),
      ],
    );
  }

  Widget details() {
    final totalStock = stock.fold(0.0, (s, r) => s + r.available);
    final active = item['is_active'] != false;
    final discontinued = item['is_discontinued'] == true;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xxs,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      children: [
        Text(
          v('item_name'),
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        if (v('item_generic_name').isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            v('item_generic_name'),
            style: const TextStyle(fontSize: 13, color: AppColors.iconDefault),
          ),
        ],
        AppSpacing.gapSm,
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            if (v('item_code').isNotEmpty)
              InfoChip(
                label: v('item_code'),
                icon: Icons.qr_code_rounded,
                style: InfoChipStyle.primary,
              ),
            InfoChip(
              label: discontinued
                  ? 'Discontinued'
                  : (active ? 'Active' : 'Inactive'),
              icon: discontinued || !active
                  ? Icons.block_rounded
                  : Icons.check_circle_outline_rounded,
              style: discontinued || !active
                  ? InfoChipStyle.secondary
                  : InfoChipStyle.primary,
            ),
            InfoChip(
              label: totalStock > 0
                  ? '${Money.qty(totalStock)} in stock'
                  : 'Out of stock',
              icon: Icons.inventory_rounded,
              style: totalStock > 0
                  ? InfoChipStyle.tertiary
                  : InfoChipStyle.secondary,
            ),
          ],
        ),
        AppSpacing.gapSm,
        InfoSection(
          title: 'Basic information',
          icon: Icons.description_outlined,
          items: [
            InfoItem('Item code', v('item_code')),
            InfoItem('MDM code', v('mdm_code')),
            InfoItem('Brand', v('brand_name')),
            InfoItem('Bar code', v('bar_code')),
          ],
          child: v('item_description').isEmpty
              ? null
              : Text(
                  v('item_description'),
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textPrimary,
                    height: 1.4,
                  ),
                ),
        ),
        if (molecules.isNotEmpty) ...[
          AppSpacing.gapSm,
          InfoSection(
            title: 'Composition',
            icon: Icons.science_outlined,
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: molecules
                  .map(
                    (m) => InfoChip(
                      label: m.display,
                      icon: Icons.bubble_chart_outlined,
                      style: InfoChipStyle.primary,
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
        AppSpacing.gapSm,
        InfoSection(
          title: 'Classification',
          icon: Icons.category_outlined,
          items: [
            InfoItem('Manufacturer', manufacturer),
            InfoItem(
              'Schedule',
              v('schedule').isNotEmpty ? v('schedule') : v('sch'),
            ),
            InfoItem('Item type', v('item_type')),
            InfoItem('Category', v('item_category')),
            InfoItem('Group', v('item_group')),
            InfoItem('Sector', v('sector')),
          ],
        ),
        AppSpacing.gapSm,
        InfoSection(
          title: 'Price, unit & tax',
          icon: Icons.currency_rupee_rounded,
          items: [
            InfoItem('Unit price', money('unit_price')),
            InfoItem('Base UOM', baseUom),
            InfoItem('HSN', v('hsn_code')),
            InfoItem('Intra-state tax', v('intra_tax_category')),
            InfoItem('Inter-state tax', v('inter_tax_category')),
            InfoItem(
              'Discount range',
              [
                pct('min_discount_pct'),
                pct('max_discount_pct'),
              ].where((x) => x.isNotEmpty).join(' – '),
            ),
          ],
        ),
        AppSpacing.gapSm,
        InfoSection(
          title: 'Packing & storage',
          icon: Icons.inventory_2_outlined,
          items: [
            InfoItem('Packing type', v('packing_type')),
            InfoItem(
              'Pack size',
              v('pack_size').isNotEmpty
                  ? v('pack_size')
                  : v('primary_pack_size'),
            ),
            InfoItem('Secondary pack', v('secondary_pack_size')),
            InfoItem('Tertiary pack', v('tertiary_pack_size')),
            InfoItem('Storage', v('ware_storage_condition')),
            InfoItem(
              'Expiry alert',
              v('ware_expiry_alert_days').isEmpty
                  ? ''
                  : '${v('ware_expiry_alert_days')} days',
            ),
          ],
        ),
        AppSpacing.gapSm,
        InfoSection(
          title: 'Stock in this store',
          icon: Icons.warehouse_outlined,
          child: stock.isEmpty
              ? const Text(
                  'No stock available',
                  style: TextStyle(fontSize: 13, color: AppColors.iconDefault),
                )
              : Column(
                  children: [
                    for (int i = 0; i < stock.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 14, color: AppColors.divider),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  stock[i].batch.isEmpty
                                      ? 'Batch'
                                      : stock[i].batch,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  [
                                    'Exp ${BillDateFormat.expiry(stock[i].expiry)}',
                                    if (stock[i].location.isNotEmpty)
                                      stock[i].location,
                                  ].join('  ·  '),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.iconDefault,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            Money.qty(stock[i].available),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.success,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}
