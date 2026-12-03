import 'package:flutter/material.dart';
import 'package:pos_billing/components/billing/status_pill.dart';
import 'package:pos_billing/components/common/info_chip.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';

/// One bill in the Billing list. No animations – it's a list row.
///
///  ┌────────────────────────────────────────┐
///  │ ▌ INV-0042                    ₹1,240   │
///  │ ▌ Ravi Kumar · 98765 43210             │
///  │ ▌ [Completed] [Paid] [Cash]  02 Dec ⏱  │
///  └────────────────────────────────────────┘
class BillCard extends StatelessWidget {
  final PosSaleModel bill;
  final VoidCallback? onTap;

  const BillCard({super.key, required this.bill, this.onTap});

  @override
  Widget build(BuildContext context) {
    final status = bill.orderStatus;
    final accent = switch (status) {
      BillOrderStatus.completed =>
        bill.isReturned ? AppColors.info : AppColors.success,
      BillOrderStatus.draft => AppColors.tertiary,
      BillOrderStatus.cancelled => AppColors.error,
    };

    return Material(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: AppColors.border),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // status accent strip
                Container(
                  width: 4,
                  margin: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(4),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    bill.invoiceNumber.isEmpty
                                        ? 'Draft bill'
                                        : bill.invoiceNumber,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  AppSpacing.gapXxs,
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.person_outline_rounded,
                                        size: 14,
                                        color: AppColors.iconDefault,
                                      ),
                                      AppSpacing.gapXxs,
                                      Flexible(
                                        child: Text(
                                          bill.displayCustomer,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: AppColors.textPrimary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            AppSpacing.gapSm,
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  Money.format(bill.totalAmount),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                AppSpacing.gapXxs,
                                Text(
                                  BillDateFormat.dateTime(bill.created),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.inputHint,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        AppSpacing.gapSm,
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            StatusPill.order(status),
                            if (status == BillOrderStatus.completed)
                              StatusPill.payment(bill.paymentStatus),
                            if (bill.isReturned) StatusPill.returned(),
                            if (bill.paymentMethodLabel.isNotEmpty &&
                                status == BillOrderStatus.completed)
                              InfoChip(
                                label: bill.paymentMethodLabel,
                                icon: Icons.account_balance_wallet_outlined,
                              ),
                            if (bill.hasPrescription)
                              const InfoChip(
                                label: 'Rx',
                                icon: Icons.medical_services_outlined,
                                style: InfoChipStyle.tertiary,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
