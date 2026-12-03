import 'package:flutter/material.dart';
import 'package:pos_billing/components/date_components/app_date_field.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// From → To date pair. The parent handles the picking rules.
class DateRangeField extends StatelessWidget {
  final DateTime? fromDate;
  final DateTime? toDate;
  final VoidCallback onFromTap;
  final VoidCallback onToTap;
  final VoidCallback onFromClear;
  final VoidCallback onToClear;

  const DateRangeField({
    super.key,
    required this.fromDate,
    required this.toDate,
    required this.onFromTap,
    required this.onToTap,
    required this.onFromClear,
    required this.onToClear,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: AppDateField(
            hint: 'From date',
            value: fromDate,
            onTap: onFromTap,
            onClear: onFromClear,
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Icon(
            Icons.arrow_forward_rounded,
            size: 16,
            color: AppColors.iconDisabled,
          ),
        ),
        Expanded(
          child: AppDateField(
            hint: 'To date',
            value: toDate,
            onTap: onToTap,
            onClear: onToClear,
          ),
        ),
      ],
    );
  }
}
