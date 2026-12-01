import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

class FormTabItem {
  final String label;
  final IconData icon;
  const FormTabItem({required this.label, required this.icon});
}

/// Horizontally scrollable tab strip with an animated underline on the active tab.
class FormTabBar extends StatelessWidget {
  final List<FormTabItem> tabs;
  final int currentIndex;
  final ValueChanged<int> onTap;

  const FormTabBar({super.key, required this.tabs, required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      decoration: const BoxDecoration(
        color: COLORS.cardBackground,
        border: Border(bottom: BorderSide(color: COLORS.border)),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: AppSpacing.screen,
        itemCount: tabs.length,
        separatorBuilder: (_, _) => AppSpacing.gapXs,
        itemBuilder: (context, i) => _TabChip(
          item: tabs[i],
          selected: i == currentIndex,
          onTap: () => onTap(i),
        ),
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  final FormTabItem item;
  final bool selected;
  final VoidCallback onTap;

  const _TabChip({required this.item, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const duration = Duration(milliseconds: 250);
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: duration,
                  padding: const EdgeInsets.all(AppSpacing.xxs + 2),
                  decoration: BoxDecoration(
                    color: selected ? COLORS.navyLight : COLORS.inputFill,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: Icon(item.icon, size: 16, color: selected ? COLORS.primary : COLORS.iconDefault),
                ),
                AppSpacing.gapXs,
                AnimatedDefaultTextStyle(
                  duration: duration,
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 14,
                    color: selected ? COLORS.primary : COLORS.iconDefault,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                  child: Text(item.label),
                ),
              ],
            ),
          ),
          const Spacer(),
          AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            height: 3,
            width: selected ? 60 : 0,
            decoration: BoxDecoration(
              color: COLORS.tertiary,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ],
      ),
    );
  }
}
