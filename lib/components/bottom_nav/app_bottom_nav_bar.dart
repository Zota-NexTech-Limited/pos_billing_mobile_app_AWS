import 'package:flutter/material.dart';
import 'package:pos_billing/components/bottom_nav/bottom_nav_item.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// Floating, rounded bottom navigation bar with animated tabs.
class AppBottomNavBar extends StatelessWidget {
  final List<BottomNavItemData> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AppBottomNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration: BoxDecoration(
          color: COLORS.cardBackground,
          borderRadius: BorderRadius.circular(36),
          border: Border.all(color: COLORS.border),
          boxShadow: [
            BoxShadow(
              color: COLORS.shadow.withValues(alpha: 0.25),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(
            items.length,
            (i) => BottomNavItem(
              data: items[i],
              isSelected: i == currentIndex,
              onTap: () => onTap(i),
            ),
          ),
        ),
      ),
    );
  }
}
