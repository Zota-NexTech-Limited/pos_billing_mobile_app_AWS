import 'package:flutter/material.dart';
import 'package:pos_billing/components/billing/status_pill.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/date_helper.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';

Color poStatusColor(PoStatus s) => switch (s) {
  PoStatus.draft => AppColors.tertiary,
  PoStatus.sent || PoStatus.confirmed || PoStatus.inTransit => AppColors.info,
  PoStatus.partiallyReceived => AppColors.warning,
  PoStatus.received || PoStatus.closed => AppColors.success,
  PoStatus.cancelled || PoStatus.voided => AppColors.error,
  PoStatus.other => AppColors.iconDefault,
};

/// One purchase order in the list. No animations.
class PoCard extends StatelessWidget {
  final PurchaseOrderModel order;
  final VoidCallback? onTap;

  const PoCard({super.key, required this.order, this.onTap});

  @override
  Widget build(BuildContext context) {
    final dead = order.status == PoStatus.cancelled || order.status == PoStatus.voided;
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
                  Icons.local_shipping_outlined,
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
                      order.poNumber.isEmpty ? 'Purchase order' : order.poNumber,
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
                      order.vendorName.isEmpty ? 'Vendor' : order.vendorName,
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
                      DateHelper.format(order.orderDate ?? order.created),
                      style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusPill(label: order.status.label, color: poStatusColor(order.status)),
                  const SizedBox(height: 6),
                  Text(
                    Money.format(order.totalAmount),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
