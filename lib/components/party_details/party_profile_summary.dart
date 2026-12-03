import 'package:flutter/material.dart';
import 'package:pos_billing/components/common/progress_summary_bar.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/party/party_list_model.dart';

/// Avatar, name, code, type/status and completion bar – sits inside the blue header.
class PartyProfileSummary extends StatelessWidget {
  final PartyListModel party;
  final int completedSections;
  final int totalSections;

  const PartyProfileSummary({
    super.key,
    required this.party,
    required this.completedSections,
    required this.totalSections,
  });

  @override
  Widget build(BuildContext context) {
    final isActive = party.isActive ?? true;
    final onPrimaryMuted = AppColors.textOnPrimary.withValues(alpha: 0.8);

    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.cardBackground,
                shape: BoxShape.circle,
              ),
              child: Text(
                party.initials,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
            AppSpacing.gapSm,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    party.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textOnPrimary,
                    ),
                  ),
                  AppSpacing.gapXxs,
                  Text(
                    [
                      party.partyCode,
                      party.phonePrimary,
                    ].where((e) => (e ?? '').isNotEmpty).join('  ·  '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: onPrimaryMuted),
                  ),
                  AppSpacing.gapXs,
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: [
                      if (party.partyTypeLabel.isNotEmpty)
                        _HeaderPill(text: party.partyTypeLabel),
                      _HeaderPill(
                        text: isActive ? 'Active' : 'Inactive',
                        dotColor: isActive
                            ? AppColors.success
                            : AppColors.error,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        AppSpacing.gapMd,
        ProgressSummaryBar(done: completedSections, total: totalSections),
      ],
    );
  }
}

class _HeaderPill extends StatelessWidget {
  final String text;
  final Color? dotColor;

  const _HeaderPill({required this.text, this.dotColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: AppColors.textOnPrimary.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.textOnPrimary, width: 1),
              ),
            ),
            AppSpacing.gapXxs,
          ],
          Text(
            text,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textOnPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
