import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// One decoration for every text field / dropdown so they all look the same.
class AppInputDecoration {
  static InputDecoration build({
    String? hint,
    Widget? prefix,
    Widget? suffix,
    bool locked = false,
    String? errorText,
    String? counterText,
  }) {
    return InputDecoration(
      isDense: true,
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.inputHint, fontSize: 14),
      prefixIcon: prefix,
      suffixIcon: suffix,
      errorText: errorText,
      errorMaxLines: 2,
      errorStyle: const TextStyle(
        color: AppColors.inputErrorText,
        fontSize: 12,
      ),
      counterText: counterText,
      filled: true,
      fillColor: locked
          ? AppColors.inputFillDisabled
          : AppColors.inputFillFocused,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 14,
      ),
      border: _border(AppColors.inputBorderEnabled),
      enabledBorder: _border(AppColors.inputBorder),
      disabledBorder: _border(AppColors.inputBorder),
      focusedBorder: _border(
        locked ? AppColors.inputBorder : AppColors.inputBorderFocused,
        locked ? 1 : 1.4,
      ),
      errorBorder: _border(AppColors.inputBorderError),
      focusedErrorBorder: _border(AppColors.inputBorderError, 1.4),
    );
  }

  static OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        borderSide: BorderSide(color: color, width: width),
      );

  static const TextStyle inputText = TextStyle(
    fontSize: 14,
    color: AppColors.inputText,
    fontWeight: FontWeight.w500,
  );
}
