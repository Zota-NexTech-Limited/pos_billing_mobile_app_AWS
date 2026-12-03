import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// Small caption on top, value below (e.g. "ACTIVE FROM / 01 Dec 2026").
class LabeledValue extends StatelessWidget {
  final String label;
  final String value;
  final CrossAxisAlignment alignment;

  const LabeledValue({
    super.key,
    required this.label,
    required this.value,
    this.alignment = CrossAxisAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 10,
            letterSpacing: 0.6,
            color: AppColors.inputHint,
            fontWeight: FontWeight.w600,
          ),
        ),
        AppSpacing.gapXxs,
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
