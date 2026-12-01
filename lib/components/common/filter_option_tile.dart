import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// Radio (single select) or checkbox (multi select) row used in filter sheets.
class FilterOptionTile extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isRadio;
  final VoidCallback onTap;

  const FilterOptionTile({
    super.key,
    required this.label,
    required this.selected,
    required this.isRadio,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: isRadio ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: isRadio ? null : BorderRadius.circular(6),
                color: selected && !isRadio ? COLORS.selectionActive : COLORS.cardBackground,
                border: Border.all(
                  color: selected ? COLORS.selectionActive : COLORS.selectionInactive,
                  width: selected && isRadio ? 6.5 : 1.5,
                ),
              ),
              child: selected && !isRadio ? const Icon(Icons.check_rounded, size: 16, color: COLORS.selectionCheck) : null,
            ),
            AppSpacing.gapSm,
            Text(
              label,
              style: TextStyle(
                fontSize: 14.5,
                color: COLORS.textPrimary,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
