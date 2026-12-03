import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pos_billing/components/billing/billing_sheet.dart';
import 'package:pos_billing/components/billing/info_grid.dart';
import 'package:pos_billing/components/billing/qty_stepper.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/info_chip.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/bill_row.dart';
import 'package:pos_billing/models/billing/billing_lookup_models.dart';
import 'package:pos_billing/repository/bill_row_builder.dart';
import 'package:pos_billing/repository/billing_repository.dart';

enum LineAction { update, remove, productDetails, alternatives }

class LineEditResult {
  final LineAction action;
  final BillRow? row;

  const LineEditResult(this.action, {this.row});
}

/// Everything about one line already on the bill – and edit it:
/// quantity, Disc %, and the batch (dropdown; the stock location follows the batch).
class BillLineSheet extends StatefulWidget {
  final BillRow row;
  final double headerPct;

  const BillLineSheet({super.key, required this.row, this.headerPct = 0});

  static Future<LineEditResult?> show(
    BuildContext context, {
    required BillRow row,
    double headerPct = 0,
  }) {
    return BillingSheet.show<LineEditResult>(
      context,
      builder: (_) => BillLineSheet(row: row, headerPct: headerPct),
    );
  }

  @override
  State<BillLineSheet> createState() => _BillLineSheetState();
}

class _BillLineSheetState extends State<BillLineSheet> {
  final repo = BillingRepository.instance;
  late BillRow row = widget.row;
  late double qty = widget.row.qty;
  late final TextEditingController discountController = TextEditingController(
    text: widget.row.discountPercentage > 0
        ? Money.qty(widget.row.discountPercentage)
        : '',
  );

  List<BatchOptionModel> batches = [];
  bool batchesLoading = true;
  bool changingBatch = false;

  @override
  void initState() {
    super.initState();
    repo.itemBatches(row.itemId).then((list) {
      if (mounted) {
        setState(() {
          batches = list;
          batchesLoading = false;
        });
      }
    });
  }

  @override
  void dispose() {
    discountController.dispose();
    super.dispose();
  }

  double get discount => double.tryParse(discountController.text.trim()) ?? 0.0;

  Future<void> changeBatch(String? batchId) async {
    if (batchId == null || batchId == row.batchId) return;
    setState(() => changingBatch = true);
    try {
      final updated = await BillRowBuilder().changeBatch(
        row,
        batchId,
        batches: batches,
      );
      if (!mounted) return;
      setState(() {
        row = updated;
        if (row.availQty != null && qty > row.availQty!) qty = row.availQty!;
      });
      AppToast.info(
        context,
        'Batch ${updated.batchNumber} · ${Money.qty(updated.availQty ?? 0)} in stock',
        title: 'Batch changed',
      );
    } on ApiException catch (e) {
      if (mounted)
        AppToast.error(context, e.message, title: "Can't use this batch");
    } catch (_) {
      if (mounted)
        AppToast.error(
          context,
          'Something went wrong while changing the batch.',
        );
    } finally {
      if (mounted) setState(() => changingBatch = false);
    }
  }

  void save() {
    if (qty <= 0) {
      AppToast.error(context, 'Enter a quantity');
      return;
    }
    final changedBatch = row.batchId != widget.row.batchId;
    final out = changedBatch ? row : widget.row;
    out
      ..qty = qty
      ..discountPercentage = discount;
    Navigator.pop(context, LineEditResult(LineAction.update, row: out));
  }

  @override
  Widget build(BuildContext context) {
    final preview = BillingCalc.lineAmounts(
      qty: qty,
      price: row.price,
      discountPercentage: BillingCalc.round2(discount + widget.headerPct),
      gstPercentage: row.gstPercentage,
    );
    return BillingSheet(
      title: 'Item on bill',
      footer: AppPrimaryButton(
        label: 'Update line',
        icon: Icons.check_rounded,
        onPressed: changingBatch ? null : save,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          // header
          Text(
            row.displayName,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          if (row.genericName.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              row.genericName,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.iconDefault,
              ),
            ),
          ],
          AppSpacing.gapSm,
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              if (row.itemCode.isNotEmpty)
                InfoChip(
                  label: row.itemCode,
                  icon: Icons.qr_code_rounded,
                  style: InfoChipStyle.primary,
                ),
              if (row.mfgName.isNotEmpty)
                InfoChip(label: row.mfgName, icon: Icons.factory_outlined),
              if (row.schedule.isNotEmpty)
                InfoChip(
                  label: 'Sch ${row.schedule}',
                  style: InfoChipStyle.tertiary,
                ),
            ],
          ),
          AppSpacing.gapSm,
          Row(
            children: [
              _ActionLink(
                icon: Icons.inventory_2_outlined,
                label: 'Product details',
                onTap: () => Navigator.pop(
                  context,
                  const LineEditResult(LineAction.productDetails),
                ),
              ),
              AppSpacing.gapXs,
              _ActionLink(
                icon: Icons.swap_horiz_rounded,
                label: 'Alternatives',
                onTap: () => Navigator.pop(
                  context,
                  const LineEditResult(LineAction.alternatives),
                ),
              ),
            ],
          ),
          AppSpacing.gapMd,

          // batch dropdown
          const _Label('Batch'),
          AppSpacing.gapXs,
          _batchDropdown(),
          AppSpacing.gapMd,

          // qty + discount
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Label(
                    row.availQty == null
                        ? 'Quantity'
                        : 'Quantity  ·  ${Money.qty(row.availQty!)} in stock',
                  ),
                  AppSpacing.gapXs,
                  QtyStepper(
                    value: qty,
                    min: 1,
                    max: (row.availQty != null && row.availQty! > 0)
                        ? row.availQty
                        : null,
                    enabled: !changingBatch,
                    onChanged: (v) => setState(() => qty = v),
                  ),
                ],
              ),
              AppSpacing.gapMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Label('Disc %'),
                    AppSpacing.gapXs,
                    SizedBox(
                      height: 44,
                      child: TextField(
                        controller: discountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d{0,2}(\.\d{0,2})?'),
                          ),
                        ],
                        onChanged: (_) => setState(() {}),
                        cursorColor: AppColors.inputCursor,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                        decoration: _box(hint: '0', suffix: '%'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          AppSpacing.gapMd,

          InfoSection(
            title: 'Line details',
            icon: Icons.receipt_rounded,
            items: [
              InfoItem('UOM', row.uomName),
              InfoItem('Location', row.locationPath),
              InfoItem(
                'Expiry',
                BillDateFormat.date(row.expiryDate),
                color: row.isNearExpiry ? AppColors.warning : null,
              ),
              InfoItem('HSN', row.hsnCode),
              InfoItem('MRP', row.mrp > 0 ? Money.format(row.mrp) : ''),
              InfoItem(
                'Price',
                row.priced
                    ? Money.format(row.price)
                    : '${Money.format(row.price)} (est.)',
              ),
              InfoItem('GST', '${Money.qty(row.gstPercentage)}%'),
              if (widget.headerPct > 0)
                InfoItem('Header disc', '${Money.qty(widget.headerPct)}%'),
              InfoItem('Taxable', Money.format(preview.taxable)),
              InfoItem(
                'CGST + SGST',
                '${Money.format(preview.cgst)} + ${Money.format(preview.sgst)}',
              ),
              InfoItem(
                'Discount',
                '− ${Money.format(preview.discount)}',
                color: AppColors.success,
              ),
              InfoItem(
                'Line total',
                Money.format(preview.total),
                color: AppColors.primary,
              ),
            ],
          ),
          AppSpacing.gapMd,
          Center(
            child: TextButton.icon(
              onPressed: () => Navigator.pop(
                context,
                const LineEditResult(LineAction.remove),
              ),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: const Text(
                'Remove from bill',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _batchDropdown() {
    // keep the current batch selectable even if it's no longer in the in-stock list
    final options = [
      if (row.batchId.isNotEmpty && !batches.any((b) => b.id == row.batchId))
        BatchOptionModel(
          id: row.batchId,
          batchNumber: row.batchNumber,
          expiryDate: row.expiryDate,
          mrp: row.mrp,
        ),
      ...batches,
    ];
    return Stack(
      alignment: Alignment.centerRight,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey('${row.batchId}-${options.length}'),
          initialValue: row.batchId.isEmpty ? null : row.batchId,
          isExpanded: true,
          onChanged: changingBatch || batchesLoading ? null : changeBatch,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.iconDefault,
          ),
          dropdownColor: AppColors.dropdownBackground,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          menuMaxHeight: 360,
          decoration: _box(
            hint: batchesLoading ? 'Loading batches…' : 'Select batch',
          ),
          selectedItemBuilder: (_) => options
              .map(
                (b) => Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${b.batchNumber.isEmpty ? 'Batch' : b.batchNumber}  ·  Exp ${BillDateFormat.expiry(b.expiryDate)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              )
              .toList(),
          items: options
              .map(
                (b) => DropdownMenuItem<String>(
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
                          'Exp ${BillDateFormat.expiry(b.expiryDate)}',
                          if (b.mrp > 0) 'MRP ${Money.format(b.mrp)}',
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
              )
              .toList(),
        ),
        if (changingBatch || batchesLoading)
          const Padding(
            padding: EdgeInsets.only(right: 40),
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            ),
          ),
      ],
    );
  }

  static InputDecoration _box({String? hint, String? suffix}) =>
      InputDecoration(
        isDense: true,
        hintText: hint,
        suffixText: suffix,
        hintStyle: const TextStyle(color: AppColors.inputHint, fontSize: 14),
        filled: true,
        fillColor: AppColors.cardBackground,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
        ),
      );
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

class _ActionLink extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionLink({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.buttonSecondary,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 7,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: AppColors.buttonSecondaryText),
              AppSpacing.gapXxs,
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.buttonSecondaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
