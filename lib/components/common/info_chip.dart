import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

enum InfoChipStyle { primary, secondary, tertiary }

class InfoChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final InfoChipStyle style;

  const InfoChip({
    super.key,
    required this.label,
    this.icon,
    this.style = InfoChipStyle.secondary,
  });

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (style) {
      InfoChipStyle.primary => (AppColors.navyLight, AppColors.primary),
      InfoChipStyle.secondary => (AppColors.inputFill, AppColors.iconDefault),
      InfoChipStyle.tertiary => (AppColors.goldLight, AppColors.tertiary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            AppSpacing.gapXxs,
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
