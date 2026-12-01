import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// "Step 1 of 9" + animated progress line (made for the gradient header).
class StepProgressBar extends StatelessWidget {
  final int current; // 1-based
  final int total;

  const StepProgressBar({super.key, required this.current, required this.total});

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? 0.0 : current / total;
    return Row(
      children: [
        Text.rich(
          TextSpan(
            text: 'Step ',
            children: [
              TextSpan(text: '$current', style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: ' of $total'),
            ],
          ),
          style: TextStyle(fontSize: 12.5, color: COLORS.textOnPrimary.withValues(alpha: 0.85)),
        ),
        AppSpacing.gapSm,
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              builder: (_, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 6,
                backgroundColor: COLORS.textOnPrimary.withValues(alpha: 0.18),
                valueColor: const AlwaysStoppedAnimation(COLORS.tertiary),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
