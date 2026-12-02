import 'package:flutter/material.dart';
import 'package:pos_billing/components/billing/status_pill.dart';
import 'package:pos_billing/components/common/info_chip.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/return_bill/credit_note_model.dart';

/// One return bill (credit note) in the Return Bill list. No animations.
class ReturnCard extends StatelessWidget {
  final CreditNoteModel note;
  final VoidCallback? onTap;

  const ReturnCard({super.key, required this.note, this.onTap});

  @override
  Widget build(BuildContext context) {
    final voided = note.isVoided;
    return Material(
      color: COLORS.cardBackground,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Ink(
          padding: AppSpacing.card,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: COLORS.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: voided ? COLORS.inputFill : COLORS.navyLight,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: Icon(
                      Icons.assignment_return_rounded,
                      size: 20,
                      color: voided ? COLORS.iconDisabled : COLORS.iconPrimary,
                    ),
                  ),
                  AppSpacing.gapSm,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          note.pcnNumber.isEmpty ? 'Return' : note.pcnNumber,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: voided ? COLORS.iconDefault : COLORS.primary,
                            decoration: voided ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          note.displayCustomer,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: COLORS.textPrimary, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.gapXs,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${Money.format(note.totalAmount)}',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: voided ? COLORS.iconDisabled : COLORS.error,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      AppSpacing.gapXxs,
                      StatusPill.returnStatus(note.status),
                    ],
                  ),
                ],
              ),
              AppSpacing.gapSm,
              const Divider(height: 1, color: COLORS.divider),
              AppSpacing.gapSm,
              Row(
                children: [
                  InfoChip(
                    label: note.billInvoice.isEmpty ? 'Bill —' : note.billInvoice,
                    icon: Icons.receipt_long_outlined,
                    style: InfoChipStyle.primary,
                  ),
                  const Spacer(),
                  const Icon(Icons.schedule_rounded, size: 13, color: COLORS.inputHint),
                  AppSpacing.gapXxs,
                  Text(
                    BillDateFormat.dateTime(note.created),
                    style: const TextStyle(fontSize: 11.5, color: COLORS.inputHint, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              if (note.reason.isNotEmpty) ...[
                AppSpacing.gapXs,
                Text(
                  '“${note.reason}”',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: COLORS.iconDefault, fontStyle: FontStyle.italic),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
