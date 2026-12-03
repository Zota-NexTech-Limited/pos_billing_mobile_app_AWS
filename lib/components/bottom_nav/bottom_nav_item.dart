import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

class BottomNavItemData {
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const BottomNavItemData({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

/// One tab (icon + label). The moving pill behind it is drawn by AppBottomNavBar;
/// this only animates its own icon / colour.
class BottomNavItem extends StatelessWidget {
  final BottomNavItemData data;
  final bool isSelected;
  final VoidCallback onTap;

  static const Duration _duration = Duration(milliseconds: 300);

  const BottomNavItem({
    super.key,
    required this.data,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppColors.iconOnPrimary : AppColors.iconDefault;

    return Semantics(
      selected: isSelected,
      button: true,
      label: data.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: isSelected ? 1.12 : 1.0,
              duration: _duration,
              curve: Curves.easeOutBack,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (child, anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: Icon(
                  isSelected ? data.activeIcon : data.icon,
                  key: ValueKey(isSelected),
                  size: 22,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xxs - 1),
            AnimatedDefaultTextStyle(
              duration: _duration,
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 11.5,
                color: color,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
              child: Text(
                data.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
