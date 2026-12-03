import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';
import 'package:pos_billing/models/return_bill/credit_note_model.dart';

/// Rounded status label with a dot – same look as [StatusBadge], any colour / text.
///
///   StatusPill.order(BillOrderStatus.completed)
///   StatusPill.payment(BillPaymentStatus.unpaid)
///   StatusPill.returnStatus('voided')
class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  final bool onDark;

  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.onDark = false,
  });

  factory StatusPill.order(BillOrderStatus s, {bool onDark = false}) =>
      StatusPill(
        label: s.label,
        onDark: onDark,
        color: switch (s) {
          BillOrderStatus.completed => AppColors.success,
          BillOrderStatus.draft => AppColors.tertiary,
          BillOrderStatus.cancelled => AppColors.error,
        },
      );

  factory StatusPill.payment(BillPaymentStatus s, {bool onDark = false}) =>
      StatusPill(
        label: s.label,
        onDark: onDark,
        color: switch (s) {
          BillPaymentStatus.paid => AppColors.success,
          BillPaymentStatus.partial => AppColors.warning,
          BillPaymentStatus.unpaid => AppColors.error,
        },
      );

  factory StatusPill.returned({bool onDark = false}) => StatusPill(
    label: 'Returned',
    color: AppColors.info,
    icon: Icons.assignment_return_rounded,
    onDark: onDark,
  );

  /// Credit note status: confirmed = done, voided = undone, draft = neutral.
  factory StatusPill.returnStatus(String status, {bool onDark = false}) {
    final s = status.trim().toLowerCase();
    final voided = CreditNoteModel.isVoidedStatus(s);
    final label = voided
        ? 'Cancelled'
        : (status.isEmpty
              ? '—'
              : status[0].toUpperCase() + status.substring(1));
    final color = voided
        ? AppColors.error
        : switch (s) {
            'confirmed' => AppColors.success,
            _ => AppColors.iconDefault,
          };
    return StatusPill(label: label, color: color, onDark: onDark);
  }

  @override
  Widget build(BuildContext context) {
    final bg = onDark
        ? AppColors.cardBackground
        : color.withValues(alpha: 0.10);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: onDark ? bg : color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(icon, size: 12, color: color)
          else
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          AppSpacing.gapXxs,
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
