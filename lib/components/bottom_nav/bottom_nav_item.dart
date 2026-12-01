import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_gradients.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

class BottomNavItemData {
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const BottomNavItemData({required this.label, required this.icon, required this.activeIcon});
}

/// Single tab: the selected tab grows into a pill, icon pops and label slides in.
class BottomNavItem extends StatelessWidget {
  final BottomNavItemData data;
  final bool isSelected;
  final VoidCallback onTap;

  static const Duration _duration = Duration(milliseconds: 350);

  const BottomNavItem({
    super.key,
    required this.data,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: isSelected,
      button: true,
      label: data.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: _duration,
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(horizontal: isSelected ? AppSpacing.md : AppSpacing.sm, vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            gradient: isSelected ? AppGradients.button : null,
            color: isSelected ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(30),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: COLORS.primary.withValues(alpha: 0.30),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : const [],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: isSelected ? 1.12 : 1.0,
                duration: _duration,
                curve: Curves.easeOutBack,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  transitionBuilder: (child, anim) => RotationTransition(
                    turns: Tween<double>(begin: 0.85, end: 1).animate(anim),
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                  child: Icon(
                    isSelected ? data.activeIcon : data.icon,
                    key: ValueKey(isSelected),
                    size: 22,
                    color: isSelected ? COLORS.iconOnPrimary : COLORS.iconDefault,
                  ),
                ),
              ),
              AnimatedSize(
                duration: _duration,
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  duration: _duration,
                  opacity: isSelected ? 1 : 0,
                  child: isSelected
                      ? Padding(
                          padding: const EdgeInsets.only(left: AppSpacing.xs),
                          child: Text(
                            data.label,
                            maxLines: 1,
                            style: const TextStyle(
                              color: COLORS.textOnPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
