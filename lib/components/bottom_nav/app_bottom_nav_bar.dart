import 'package:flutter/material.dart';
import 'package:pos_billing/components/bottom_nav/bottom_nav_item.dart';
import 'package:pos_billing/helper/app_gradients.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// Floating bottom navigation bar.
/// The orange selected pill FLOWS (slides) from the old tab to the new one,
/// stretching slightly while it moves.
class AppBottomNavBar extends StatelessWidget {
  final List<BottomNavItemData> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  static const double _height = 62;
  static const Duration _duration = Duration(milliseconds: 450);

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
        height: _height + AppSpacing.xs * 2,
        margin: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(36),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadow.withValues(alpha: 0.25),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final tabWidth = constraints.maxWidth / items.length;
            return Stack(
              children: [
                // sliding pill
                AnimatedPositioned(
                  duration: _duration,
                  curve: Curves.easeOutBack,
                  left: tabWidth * currentIndex,
                  top: 0,
                  bottom: 0,
                  width: tabWidth,
                  child: TweenAnimationBuilder<double>(
                    // restarts on every tab change → small "stretch" while flowing
                    key: ValueKey(currentIndex),
                    tween: Tween(begin: 0.82, end: 1),
                    duration: _duration,
                    curve: Curves.elasticOut,
                    builder: (_, scaleX, child) =>
                        Transform.scale(scaleX: scaleX, child: child),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: AppGradients.button,
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.35),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // tabs
                Row(
                  children: List.generate(
                    items.length,
                    (i) => Expanded(
                      child: BottomNavItem(
                        data: items[i],
                        isSelected: i == currentIndex,
                        onTap: () => onTap(i),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
