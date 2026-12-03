import 'package:flutter/services.dart';

/// Reusable input formatters (stop invalid characters while typing).
class AppInputFormatters {
  static final digitsOnly = FilteringTextInputFormatter.digitsOnly;

  /// 123, 123.4, 123.45, -12.5
  static final decimal = FilteringTextInputFormatter.allow(
    RegExp(r'^-?\d*\.?\d{0,2}'),
  );

  /// -12.345678 (coordinates, up to 8 decimals)
  static final coordinate = FilteringTextInputFormatter.allow(
    RegExp(r'^-?\d{0,3}\.?\d{0,8}'),
  );

  static final alphaNumeric = FilteringTextInputFormatter.allow(
    RegExp(r'[a-zA-Z0-9]'),
  );

  static final upperCase = UpperCaseTextFormatter();
}

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}
