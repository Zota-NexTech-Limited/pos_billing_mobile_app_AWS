import 'package:flutter/material.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/helper/app_gradients.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';

/// Fixed bottom bar of the bill / return forms:
///
///   Total  ₹1,240           [ Save draft ] [ Collect ₹1,240 ]
///   3 items · 5 qty
class BillBottomBar extends StatelessWidget {
  final String caption;
  final double amount;
  final String? subtitle;
  final String primaryLabel;
  final IconData? primaryIcon;
  final VoidCallback? onPrimary;
  final bool primaryLoading;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool secondaryLoading;
  final Color amountColor;

  const BillBottomBar({
    super.key,
    required this.caption,
    required this.amount,
    required this.primaryLabel,
    required this.onPrimary,
    this.subtitle,
    this.primaryIcon,
    this.primaryLoading = false,
    this.secondaryLabel,
    this.onSecondary,
    this.secondaryLoading = false,
    this.amountColor = AppColors.textPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.20),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        caption.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 10.5,
                          letterSpacing: 0.6,
                          color: AppColors.inputHint,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween(
                              begin: const Offset(0, 0.3),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: Text(
                          Money.format(amount),
                          key: ValueKey(amount),
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: amountColor,
                          ),
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.iconDefault,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
                if (secondaryLabel != null) ...[
                  SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: secondaryLoading ? null : onSecondary,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.buttonSecondaryText,
                        backgroundColor: AppColors.buttonSecondary,
                        side: BorderSide.none,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusMd,
                          ),
                        ),
                      ),
                      child: secondaryLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.buttonSecondaryText,
                              ),
                            )
                          : Text(
                              secondaryLabel!,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  AppSpacing.gapXs,
                ],
                AppPrimaryButton(
                  label: primaryLabel,
                  icon: primaryIcon,
                  expand: false,
                  height: 48,
                  isLoading: primaryLoading,
                  onPressed: onPrimary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Gradient headline card on detail screens (bill / return).
class HeroAmountCard extends StatelessWidget {
  final String caption;
  final double amount;
  final String title;
  final String subtitle;
  final List<Widget> badges;
  final IconData icon;

  const HeroAmountCard({
    super.key,
    required this.caption,
    required this.amount,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.badges = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppGradients.appBar,
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -30,
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.textOnPrimary.withValues(alpha: 0.08),
                ),
              ),
            ),
            Positioned(
              right: 18,
              bottom: 14,
              child: Icon(
                icon,
                size: 56,
                color: AppColors.textOnPrimary.withValues(alpha: 0.14),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md + 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textOnPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textOnPrimary.withValues(alpha: 0.8),
                    ),
                  ),
                  AppSpacing.gapMd,
                  Text(
                    caption,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textOnPrimary.withValues(alpha: 0.85),
                    ),
                  ),
                  Text(
                    Money.format(amount),
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textOnPrimary,
                    ),
                  ),
                  if (badges.isNotEmpty) ...[
                    AppSpacing.gapSm,
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: badges,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
