import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/party/party_section.dart';

/// One row on Party Details: icon | title + subtitle | status | ›
/// Status: ✓ (complete), count chip (list sections), or "Add +" (empty).
class SectionTile extends StatelessWidget {
  final PartySection section;
  final PartySectionStatus status;
  final String? subtitle;
  final bool isRequired;
  final VoidCallback onTap;

  const SectionTile({
    super.key,
    required this.section,
    required this.status,
    required this.onTap,
    this.subtitle,
    this.isRequired = false,
  });

  bool get _hasData => status.isComplete || status.recordCount > 0;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: COLORS.cardBackground,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Ink(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: COLORS.border),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _hasData ? COLORS.navyLight : COLORS.inputFill,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: Icon(section.icon, size: 22, color: _hasData ? COLORS.primary : COLORS.iconDefault),
              ),
              AppSpacing.gapSm,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            section.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: COLORS.textPrimary),
                          ),
                        ),
                        if (isRequired && !_hasData) ...[
                          AppSpacing.gapXxs,
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(color: COLORS.error, shape: BoxShape.circle),
                          ),
                        ],
                      ],
                    ),
                    AppSpacing.gapXxs,
                    Text(
                      subtitle ?? section.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: COLORS.iconDefault),
                    ),
                  ],
                ),
              ),
              AppSpacing.gapXs,
              _statusWidget(),
              const Icon(Icons.chevron_right_rounded, color: COLORS.iconDisabled),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusWidget() {
    if (section.readOnly) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: COLORS.inputFill, border: Border.all(color: COLORS.border)),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.visibility_outlined, size: 14, color: COLORS.iconDefault),
            SizedBox(width: 3),
            Text('View', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: COLORS.iconDefault)),
          ],
        ),
      );
    }
    // filled (or has at least one record) → green tick
    if (_hasData) {
      return const Icon(Icons.check_circle_rounded, size: 22, color: COLORS.success);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: COLORS.accentLight,
        border: Border.all(color: COLORS.accent.withValues(alpha: 0.4)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Add', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: COLORS.accent)),
          SizedBox(width: 2),
          Icon(Icons.add_rounded, size: 14, color: COLORS.accent),
        ],
      ),
    );
  }
}
