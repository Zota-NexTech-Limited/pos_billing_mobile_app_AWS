import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// Back | Next (or Save on the last step) – fixed at the bottom of form screens.
class FormBottomBar extends StatelessWidget {
  final bool showBack;
  final bool isLastStep;
  final bool isLoading;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final String nextLabel;
  final String saveLabel;

  const FormBottomBar({
    super.key,
    required this.showBack,
    required this.isLastStep,
    required this.onBack,
    required this.onNext,
    this.isLoading = false,
    this.nextLabel = 'Next',
    this.saveLabel = 'Save',
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd));
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.sm),
      decoration: BoxDecoration(
        color: COLORS.cardBackground,
        boxShadow: [
          BoxShadow(color: COLORS.shadow.withValues(alpha: 0.18), blurRadius: 16, offset: const Offset(0, -4)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              child: showBack
                  ? Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: SizedBox(
                        height: 50,
                        child: OutlinedButton.icon(
                          onPressed: onBack,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: COLORS.primary,
                            side: const BorderSide(color: COLORS.border),
                            shape: shape,
                          ),
                          icon: const Icon(Icons.arrow_back_rounded, size: 18),
                          label: const Text('Back', style: TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            Expanded(
              child: SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: isLoading ? null : onNext,
                  style: FilledButton.styleFrom(
                    backgroundColor: isLastStep ? COLORS.success : COLORS.buttonPrimary,
                    foregroundColor: COLORS.buttonPrimaryText,
                    shape: shape,
                  ),
                  child: isLoading
                      ? const SizedBox(
                          width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: COLORS.textOnPrimary))
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(isLastStep ? saveLabel : nextLabel,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                            AppSpacing.gapXs,
                            Icon(isLastStep ? Icons.check_rounded : Icons.arrow_forward_rounded, size: 18),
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
