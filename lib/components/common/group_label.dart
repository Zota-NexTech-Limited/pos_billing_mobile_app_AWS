import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// "── Individual only ──" divider label between groups of rows.
class GroupLabel extends StatelessWidget {
  final String text;

  const GroupLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          text.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 0.8,
            fontWeight: FontWeight.w700,
            color: AppColors.iconDefault,
          ),
        ),
        AppSpacing.gapXs,
        const Expanded(child: Divider(color: AppColors.border, height: 1)),
      ],
    );
  }
}
