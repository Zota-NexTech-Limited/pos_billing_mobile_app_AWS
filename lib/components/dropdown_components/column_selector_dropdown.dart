import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// Compact dropdown that opens a rounded popup menu (e.g. "All columns").
class AppDropdownSelector<T> extends StatelessWidget {
  final T value;
  final List<T> items;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;
  final double width;

  const AppDropdownSelector({
    super.key,
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onSelected,
    this.width = 130,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      initialValue: value,
      onSelected: onSelected,
      offset: const Offset(0, AppSpacing.fieldHeight + AppSpacing.xxs),
      color: AppColors.dropdownBackground,
      elevation: 8,
      shadowColor: AppColors.shadow.withValues(alpha: 0.4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      itemBuilder: (_) => items
          .map(
            (e) => PopupMenuItem<T>(
              value: e,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      labelOf(e),
                      style: TextStyle(
                        color: e == value
                            ? AppColors.primary
                            : AppColors.dropdownText,
                        fontSize: 14,
                        fontWeight: e == value
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (e == value)
                    const Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                ],
              ),
            ),
          )
          .toList(),
      child: Container(
        width: width,
        height: AppSpacing.fieldHeight,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.inputFillFocused,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.inputBorder),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.view_column_outlined,
              size: 18,
              color: AppColors.iconDefault,
            ),
            AppSpacing.gapXxs,
            Expanded(
              child: Text(
                labelOf(value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppColors.iconDefault,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
