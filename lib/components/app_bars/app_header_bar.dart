import 'package:flutter/material.dart';
import 'package:pos_billing/components/app_bars/header_action_button.dart';
import 'package:pos_billing/helper/app_gradients.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// Fixed gradient header used on every main screen.
///
///  ┌──────────────────────────────────────┐
///  │ [icon]  Title              (a) (b)   │
///  │         subtitle                     │
///  │ [ bottom widget e.g. search bar ]    │
///  └──────────────────────────────────────┘
class AppHeaderBar extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? leadingIcon;

  /// When set, a back button is shown instead of [leadingIcon].
  final VoidCallback? onBack;
  final List<Widget> actions;
  final Widget? bottom;

  const AppHeaderBar({
    super.key,
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.onBack,
    this.actions = const [],
    this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppGradients.appBar,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(AppSpacing.radiusXl),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(AppSpacing.radiusXl),
        ),
        child: Stack(
          children: [
            // soft decorative circles
            const Positioned(
              top: -40,
              right: -30,
              child: _Bubble(size: 140, alpha: 0.07),
            ),
            const Positioned(
              bottom: -50,
              left: -40,
              child: _Bubble(size: 120, alpha: 0.05),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        if (onBack != null) ...[
                          HeaderActionButton(
                            icon: Icons.arrow_back_rounded,
                            onTap: onBack!,
                            tooltip: 'Back',
                          ),
                          AppSpacing.gapSm,
                        ] else if (leadingIcon != null) ...[
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.textOnPrimary.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusMd,
                              ),
                            ),
                            child: Icon(
                              leadingIcon,
                              color: AppColors.iconOnPrimary,
                              size: 22,
                            ),
                          ),
                          AppSpacing.gapSm,
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textOnPrimary,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (subtitle != null) ...[
                                AppSpacing.gapXxs,
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 250),
                                  child: Text(
                                    subtitle!,
                                    key: ValueKey(subtitle),
                                    style: TextStyle(
                                      color: AppColors.textOnPrimary.withValues(
                                        alpha: 0.75,
                                      ),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        for (int i = 0; i < actions.length; i++) ...[
                          if (i > 0) AppSpacing.gapXs,
                          actions[i],
                        ],
                      ],
                    ),
                    if (bottom != null) ...[AppSpacing.gapMd, bottom!],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final double size;
  final double alpha;

  const _Bubble({required this.size, required this.alpha});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.textOnPrimary.withValues(alpha: alpha),
      ),
    );
  }
}
