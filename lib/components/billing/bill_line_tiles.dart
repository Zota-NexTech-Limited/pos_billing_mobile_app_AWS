import 'package:flutter/material.dart';
import 'package:pos_billing/components/billing/qty_stepper.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/bill_row.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';

/// Editable line on the bill being built.
class BillRowTile extends StatelessWidget {
  final BillRow row;
  final int index;
  final ValueChanged<double> onQtyChanged;
  final VoidCallback onRemove;
  final VoidCallback onEditDiscount;

  /// Opens the full line details (batch dropdown, product info …).
  final VoidCallback? onTap;
  final bool enabled;

  const BillRowTile({
    super.key,
    required this.row,
    required this.index,
    required this.onQtyChanged,
    required this.onRemove,
    required this.onEditDiscount,
    this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final a = row.amounts;
    final overStock = row.availQty != null && row.qty > row.availQty!;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: _tile(a, overStock),
      ),
    );
  }

  Widget _tile(LineAmounts a, bool overStock) {
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.sm, AppSpacing.xxs, AppSpacing.sm),
      decoration: BoxDecoration(
        color: COLORS.cardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: overStock ? COLORS.error.withValues(alpha: 0.5) : COLORS.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _IndexBadge(index: index),
              AppSpacing.gapSm,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: COLORS.textPrimary),
                    ),
                    const SizedBox(height: 3),
                    _MetaLine(parts: [
                      if (row.itemCode.isNotEmpty) row.itemCode,
                      if (row.uomName.isNotEmpty) row.uomName,
                    ]),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: COLORS.navyLight,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: COLORS.secondary),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.inventory_2_outlined, size: 12, color: COLORS.primary),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    row.batchNumber.isEmpty ? 'Batch' : row.batchNumber,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: COLORS.primary),
                                  ),
                                ),
                                const Icon(Icons.arrow_drop_down_rounded, size: 16, color: COLORS.primary),
                              ],
                            ),
                          ),
                        ),
                        if (row.expiryDate != null) ...[
                          AppSpacing.gapXs,
                          Text(
                            'Exp ${BillDateFormat.expiry(row.expiryDate)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: row.isNearExpiry ? COLORS.warning : COLORS.inputHint,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: enabled ? onRemove : null,
                visualDensity: VisualDensity.compact,
                tooltip: 'Remove',
                icon: const Icon(Icons.delete_outline_rounded, size: 20, color: COLORS.iconError),
              ),
            ],
          ),
          AppSpacing.gapXs,
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${Money.format(row.price)} × ${Money.qty(row.qty)}',
                            style: const TextStyle(fontSize: 12.5, color: COLORS.iconDefault, fontWeight: FontWeight.w600),
                          ),
                          AppSpacing.gapXs,
                          InkWell(
                            onTap: enabled ? onEditDiscount : null,
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: row.discountPercentage > 0 ? COLORS.goldLight : COLORS.inputFill,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                row.discountPercentage > 0 ? '−${Money.qty(row.discountPercentage)}%' : '+ Disc',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: row.discountPercentage > 0 ? COLORS.tertiary : COLORS.iconDefault,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (!row.priced) ...[
                            const SizedBox(
                              width: 10,
                              height: 10,
                              child: CircularProgressIndicator(strokeWidth: 1.6, color: COLORS.primary),
                            ),
                            AppSpacing.gapXxs,
                          ],
                          Text(
                            Money.format(a.total),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: COLORS.textPrimary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          if (row.mrp > 0 && row.mrp > row.price) ...[
                            AppSpacing.gapXs,
                            Text(
                              'MRP ${Money.format(row.mrp)}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: COLORS.inputHint,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                QtyStepper(
                  value: row.qty,
                  min: 1,
                  max: row.availQty,
                  compact: true,
                  enabled: enabled,
                  onChanged: onQtyChanged,
                ),
              ],
            ),
          ),
          if (overStock) ...[
            AppSpacing.gapXs,
            Text(
              'Only ${Money.qty(row.availQty!)} in stock for this batch',
              style: const TextStyle(fontSize: 11.5, color: COLORS.error, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}

/// Read-only line on bill / return detail screens.
class SaleLineTile extends StatelessWidget {
  final PosSaleLineModel line;
  final int index;
  final bool isReturn;

  const SaleLineTile({super.key, required this.line, required this.index, this.isReturn = false});

  @override
  Widget build(BuildContext context) {
    final isFree = line.isFreeGoods;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _IndexBadge(index: index),
          AppSpacing.gapSm,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.displayName,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: COLORS.textPrimary),
                ),
                const SizedBox(height: 3),
                _MetaLine(parts: [
                  if (line.batchNumber.isNotEmpty) 'Batch ${line.batchNumber}',
                  if (line.expiryDate != null) 'Exp ${BillDateFormat.expiry(line.expiryDate)}',
                  if (line.gstPercentage > 0) 'GST ${Money.qty(line.gstPercentage)}%',
                ]),
                const SizedBox(height: 3),
                Text(
                  [
                    isFree
                        ? 'Free × ${Money.qty(line.freeQuantity)}'
                        : '${Money.qty(line.quantity)} ${line.uomName.isEmpty ? '' : '${line.uomName} '}× ${Money.format(line.unitPrice)}',
                    if (!isFree && line.freeQuantity > 0) '+${Money.qty(line.freeQuantity)} free',
                    if (line.discountAmount > 0) '−${Money.format(line.discountAmount)}',
                  ].join('   '),
                  style: const TextStyle(fontSize: 12, color: COLORS.iconDefault, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          AppSpacing.gapSm,
          Text(
            isFree ? 'FREE' : Money.format(line.totalAmount),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: isFree ? COLORS.success : (isReturn ? COLORS.error : COLORS.textPrimary),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _IndexBadge extends StatelessWidget {
  final int index;

  const _IndexBadge({required this.index});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: COLORS.navyLight, borderRadius: BorderRadius.circular(7)),
      child: Text(
        '${index + 1}',
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: COLORS.primary),
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  final List<String> parts;
  final bool warn;

  const _MetaLine({required this.parts, this.warn = false});

  @override
  Widget build(BuildContext context) {
    if (parts.isEmpty) return const SizedBox.shrink();
    return Text(
      parts.join('  ·  '),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11.5,
        color: warn ? COLORS.warning : COLORS.inputHint,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
