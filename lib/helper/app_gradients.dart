import 'package:flutter/material.dart';
import 'package:pos_billing/helper/colors.dart';

/// 3-shade orange gradients used on app bars and buttons.
class AppGradients {
  static const List<Color> _shades = [
    AppColors.primaryGradientStart, // light
    AppColors.primaryGradientCenter, // brand
    AppColors.primaryGradientEnd, // dark
  ];

  /// App bars / headers (diagonal).
  static const LinearGradient appBar = LinearGradient(
    colors: _shades,
    stops: [0.0, 0.5, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Buttons, selected nav pill, highlight cards (left → right).
  static const LinearGradient button = LinearGradient(
    colors: _shades,
    stops: [0.0, 0.55, 1.0],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  /// Disabled button.
  static const LinearGradient disabled = LinearGradient(
    colors: [AppColors.buttonDisabled, AppColors.buttonDisabled],
  );
}
