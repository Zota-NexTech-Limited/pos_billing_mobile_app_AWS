import 'package:flutter/material.dart';
import 'package:pos_billing/components/animation_components/animated_entry.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/helper/app_gradients.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// Brand splash while the session / store loads. With [errorTitle] set it shows the web's
/// "Unable to load session" panel with Retry and Back to login.
class SplashScreen extends StatelessWidget {
  final String? errorTitle;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final VoidCallback? onBackToLogin;

  const SplashScreen({
    super.key,
    this.errorTitle,
    this.errorMessage,
    this.onRetry,
    this.onBackToLogin,
  });

  @override
  Widget build(BuildContext context) {
    final isError = errorTitle != null;
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: AppGradients.appBar),
        child: Stack(
          children: [
            const Positioned(
              top: -60,
              right: -50,
              child: _Bubble(size: 220, alpha: 0.08),
            ),
            const Positioned(
              bottom: -80,
              left: -60,
              child: _Bubble(size: 260, alpha: 0.06),
            ),
            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppLogoBadge(size: 84),
                      AppSpacing.gapMd,
                      const Text(
                        'POS Billing',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textOnPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Billing · Returns · Parties',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textOnPrimary.withValues(alpha: 0.8),
                        ),
                      ),
                      const SizedBox(height: 40),
                      if (!isError)
                        const SizedBox(
                          width: 26,
                          height: 26,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.6,
                            color: AppColors.textOnPrimary,
                          ),
                        )
                      else
                        AnimatedEntry(
                          child: Container(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            decoration: BoxDecoration(
                              color: AppColors.cardBackground,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusXl,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.shadow.withValues(
                                    alpha: 0.3,
                                  ),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: AppColors.error.withValues(
                                      alpha: 0.1,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.cloud_off_rounded,
                                    color: AppColors.error,
                                    size: 28,
                                  ),
                                ),
                                AppSpacing.gapSm,
                                Text(
                                  errorTitle!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                if ((errorMessage ?? '').isNotEmpty) ...[
                                  AppSpacing.gapXs,
                                  Text(
                                    errorMessage!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      color: AppColors.iconDefault,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                                AppSpacing.gapLg,
                                AppPrimaryButton(
                                  label: 'Retry',
                                  icon: Icons.refresh_rounded,
                                  onPressed: onRetry,
                                ),
                                AppSpacing.gapXs,
                                TextButton(
                                  onPressed: onBackToLogin,
                                  child: const Text(
                                    'Back to login',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// White rounded logo tile used on splash and login.
class AppLogoBadge extends StatelessWidget {
  final double size;

  const AppLogoBadge({super.key, this.size = 72});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius:  BorderRadius.circular(size * 0.28),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(size * 0.28),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryGradientEnd.withValues(alpha: 0.35),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Image.asset('assets/image/playstore.png'),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final double size;
  final double alpha;

  const _Bubble({required this.size, required this.alpha});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.textOnPrimary.withValues(alpha: alpha),
    ),
  );
}
