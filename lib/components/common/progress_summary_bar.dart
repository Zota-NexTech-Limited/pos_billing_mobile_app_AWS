import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// "3 of 9 complete" + animated progress line (made for the gradient header).
class ProgressSummaryBar extends StatelessWidget {
  final int done;
  final int total;
  final String suffix;

  const ProgressSummaryBar({
    super.key,
    required this.done,
    required this.total,
    this.suffix = 'complete',
  });

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? 0.0 : done / total;
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (_, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 6,
                backgroundColor: AppColors.textOnPrimary.withValues(
                  alpha: 0.22,
                ),
                valueColor: const AlwaysStoppedAnimation(
                  AppColors.textOnPrimary,
                ),
              ),
            ),
          ),
        ),
        AppSpacing.gapSm,
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$done',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              TextSpan(text: ' of $total $suffix'),
            ],
          ),
          style: TextStyle(
            fontSize: 12.5,
            color: AppColors.textOnPrimary.withValues(alpha: 0.9),
          ),
        ),
      ],
    );
  }
}
