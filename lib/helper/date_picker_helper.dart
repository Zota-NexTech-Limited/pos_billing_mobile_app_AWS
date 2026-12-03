import 'package:flutter/material.dart';
import 'package:pos_billing/helper/colors.dart';

/// Date pickers that enforce: From ≤ To.
class DatePickerHelper {
  /// From date can't be after [toDate].
  static Future<DateTime?> pickFromDate(
    BuildContext context, {
    DateTime? fromDate,
    DateTime? toDate,
  }) {
    return _show(
      context,
      initial: fromDate ?? toDate ?? DateTime.now(),
      first: DateTime(2000),
      last: toDate ?? DateTime(2100),
    );
  }

  /// To date can't be before [fromDate].
  static Future<DateTime?> pickToDate(
    BuildContext context, {
    DateTime? fromDate,
    DateTime? toDate,
  }) {
    return _show(
      context,
      initial: toDate ?? fromDate ?? DateTime.now(),
      first: fromDate ?? DateTime(2000),
      last: DateTime(2100),
    );
  }

  static Future<DateTime?> _show(
    BuildContext context, {
    required DateTime initial,
    required DateTime first,
    required DateTime last,
  }) {
    final safeInitial = initial.isBefore(first)
        ? first
        : (initial.isAfter(last) ? last : initial);
    return showDatePicker(
      context: context,
      initialDate: safeInitial,
      firstDate: first,
      lastDate: last,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(
            context,
          ).colorScheme.copyWith(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
  }
}
