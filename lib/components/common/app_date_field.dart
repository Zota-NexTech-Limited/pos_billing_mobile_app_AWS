import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/date_helper.dart';

/// Tappable date box. Shows a clear (x) button when a date is selected.
class AppDateField extends StatelessWidget {
  final String hint;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback onClear;

  const AppDateField({
    super.key,
    required this.hint,
    required this.value,
    required this.onTap,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          height: AppSpacing.fieldHeight,
          padding: const EdgeInsets.only(left: AppSpacing.sm, right: AppSpacing.xxs),
          decoration: BoxDecoration(
            color: hasValue ? COLORS.navyLight : COLORS.inputFillFocused,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: hasValue ? COLORS.inputBorderFocused : COLORS.inputBorder),
          ),
          child: Row(
            children: [
              Icon(Icons.calendar_today_rounded, size: 16, color: hasValue ? COLORS.iconPrimary : COLORS.iconDefault),
              AppSpacing.gapXs,
              Expanded(
                child: Text(
                  hasValue ? DateHelper.format(value) : hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: hasValue ? COLORS.textPrimary : COLORS.inputHint,
                    fontWeight: hasValue ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              if (hasValue)
                InkResponse(
                  onTap: onClear,
                  radius: 16,
                  child: const Padding(
                    padding: EdgeInsets.all(AppSpacing.xxs),
                    child: Icon(Icons.close_rounded, size: 16, color: COLORS.iconDefault),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
