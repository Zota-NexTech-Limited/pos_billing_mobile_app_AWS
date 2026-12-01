import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// White card with icon + title + subtitle and evenly spaced fields.
class FormSectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final List<Widget> children;

  const FormSectionCard({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: AppSpacing.card,
      decoration: BoxDecoration(
        color: COLORS.cardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: COLORS.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: COLORS.navyLight,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  child: Icon(icon, size: 20, color: COLORS.iconPrimary),
                ),
                AppSpacing.gapSm,
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: COLORS.textPrimary)),
                    if (subtitle != null) ...[
                      AppSpacing.gapXxs,
                      Text(subtitle!, style: const TextStyle(fontSize: 12.5, color: COLORS.iconDefault)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          AppSpacing.gapMd,
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0) AppSpacing.gapMd,
            children[i],
          ],
        ],
      ),
    );
  }
}
