import 'package:flutter/material.dart';
import 'package:pos_billing/components/billing/status_pill.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/date_helper.dart';
import 'package:pos_billing/models/grn/grn_models.dart';

Color grnStatusColor(GrnStatus s) => switch (s) {
  GrnStatus.draft => AppColors.tertiary,
  GrnStatus.confirmed => AppColors.success,
  GrnStatus.voided => AppColors.error,
  GrnStatus.other => AppColors.iconDefault,
};

/// One goods receipt in the list. No animations.
class GrnCard extends StatelessWidget {
  final GrnModel grn;
  final VoidCallback? onTap;

  const GrnCard({super.key, required this.grn, this.onTap});

  @override
  Widget build(BuildContext context) {
    final dead = grn.status == GrnStatus.voided;
    final source = grn.poNumber.isNotEmpty
        ? grn.poNumber
        : (grn.sourceWarehouseId.isNotEmpty ? 'Store transfer' : 'Without PO');
    return Material(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Ink(
          padding: AppSpacing.card,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: dead ? AppColors.inputFill : AppColors.navyLight,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: Icon(
                  Icons.move_to_inbox_outlined,
                  size: 20,
                  color: dead ? AppColors.iconDisabled : AppColors.iconPrimary,
                ),
              ),
              AppSpacing.gapSm,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      grn.prNumber.isEmpty ? 'Goods receipt' : grn.prNumber,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: dead ? AppColors.iconDefault : AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      grn.vendorName.isEmpty ? 'Vendor' : grn.vendorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${DateHelper.format(grn.receiptDate ?? grn.created)} · $source',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
                    ),
                  ],
                ),
              ),
              AppSpacing.gapXs,
              StatusPill(label: grn.status.label, color: grnStatusColor(grn.status)),
            ],
          ),
        ),
      ),
    );
  }
}
