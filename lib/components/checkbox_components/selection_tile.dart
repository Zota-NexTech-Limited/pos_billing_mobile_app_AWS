import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// Radio (single select) or checkbox (multi select) row.
/// [compact] = true sizes the tile to its content (for use inside Wrap).
class SelectionTile extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isRadio;
  final bool compact;
  final VoidCallback onTap;

  const SelectionTile({
    super.key,
    required this.label,
    required this.selected,
    required this.isRadio,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.xs,
          horizontal: AppSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: isRadio ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: isRadio ? null : BorderRadius.circular(6),
                color: selected && !isRadio
                    ? AppColors.selectionActive
                    : AppColors.cardBackground,
                border: Border.all(
                  color: selected
                      ? AppColors.selectionActive
                      : AppColors.selectionInactive,
                  width: selected && isRadio ? 6.5 : 1.5,
                ),
              ),
              child: selected && !isRadio
                  ? const Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: AppColors.selectionCheck,
                    )
                  : null,
            ),
            AppSpacing.gapSm,
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  color: AppColors.textPrimary,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
