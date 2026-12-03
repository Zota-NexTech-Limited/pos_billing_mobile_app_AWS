import 'package:flutter/material.dart';

/// App theme
///
///  ORANGE theme – brand #F16722
///  3 shades used as gradient on app bars & buttons (see AppGradients):
///    light  #FF8A4C  →  brand #F16722  →  dark #D4500E
///  PEACH tint #FFF1EB → soft backgrounds (chips, selected options, icon boxes)
///
/// Use these instead of literal colors so every screen stays on theme.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFFF16722); // Brand orange
  static const Color secondary = Color(0xFFFFD3BD); // Light orange
  static const Color tertiary = Color(0xFFB7791F); // Gold

  // Accent = same orange family (kept for existing usages)
  static const Color accent = Color(0xFFF16722);
  static const Color accentDark = Color(0xFFD4500E);
  static const Color accentLight = Color(0xFFFFF1EB);

  // Surfaces
  static const Color background = Color(0xFFF8F6F4);
  static const Color cardBackground = Color(0xFFFFFFFF);

  // Text
  static const Color textPrimary = Color(0xFF202938);
  static const Color textSecondary = Color(0xFF202938);
  static const Color textTertiary = Color(0xFFB7791F);

  // Status colors
  static const Color success = Color(0xFF16845B);
  static const Color error = Color(0xFFDC4545);

  // Optional supporting colors
  static const Color border = Color(0xFFE2E8F0);
  static const Color divider = Color(0xFFE8ECF2);
  static const Color disabled = Color(0xFFCBD5E1);
  static const Color goldLight = Color(0xFFF7E8C5);
  static const Color navyLight = Color(
    0xFFFFF1EB,
  ); // peach primary tint (chips, icon boxes) – name kept for existing usages

  static const Color primaryCardBorder = Color(0xFFF16722);
  static const Color secondaryCardBorder = Color(0xFFFFD3BD);
  static const Color tertiaryCardBorder = Color(0xFFB7791F);

  // Icon colors
  static const Color iconPrimary = Color(0xFFF16722); // Brand orange
  static const Color iconSecondary = Color(0xFFFFD3BD); // Light orange
  static const Color iconDefault = Color(0xFF64748B); // Slate
  static const Color iconOnPrimary = Color(0xFFFFFFFF); // White
  static const Color iconDisabled = Color(0xFFCBD5E1); // Grey
  static const Color iconSuccess = Color(0xFF16845B); // Green
  static const Color iconError = Color(0xFFDC4545); // Red

  // Input field colors
  static const Color inputFill = Color(0xFFF4F6FA);
  static const Color inputFillFocused = Color(0xFFFFFFFF);
  static const Color inputFillDisabled = Color(0xFFEEF1F5);

  static const Color inputBorder = Color(0xFFE2E8F0);
  static const Color inputBorderFocused = Color(0xFFF16722); // accent
  static const Color inputBorderError = Color(0xFFDC4545);
  static const Color inputBorderEnabled = Color(0xFFCBD5E1);

  static const Color inputText = Color(0xFF202938);
  static const Color inputHint = Color(0xFF94A3B8);
  static const Color inputLabel = Color(0xFF202938);
  static const Color inputPrefixIcon = Color(0xFF64748B);
  static const Color inputSuffixIcon = Color(0xFF64748B);

  static const Color inputCursor = Color(0xFFF16722); // accent
  static const Color inputSelection = Color(0xFFFFD3BD);
  static const Color inputErrorText = Color(0xFFDC4545);

  // Button colors
  static const Color buttonPrimary = Color(0xFFF16722); // accent – main actions
  static const Color buttonPrimaryText = Color(0xFFFFFFFF);
  static const Color buttonSecondary = Color(
    0xFFFFF1EB,
  ); // peach – secondary actions
  static const Color buttonSecondaryText = Color(0xFFD4500E);
  static const Color buttonDisabled = Color(0xFFE2E8F0);
  static const Color buttonDisabledText = Color(0xFF94A3B8);

  // Selection controls: checkbox, radio, switch
  static const Color selectionActive = Color(0xFFF16722); // accent
  static const Color selectionInactive = Color(0xFFCBD5E1);
  static const Color selectionCheck = Color(0xFFFFFFFF);

  // Dropdown and popup
  static const Color dropdownBackground = Color(0xFFFFFFFF);
  static const Color dropdownSelected = Color(0xFFFFF1EB);
  static const Color dropdownText = Color(0xFF202938);

  // Snackbar and feedback
  static const Color snackbarBackground = Color(0xFF202938);
  static const Color snackbarText = Color(0xFFFFFFFF);
  static const Color warning = Color(0xFFB7791F);
  static const Color info = Color(0xFF2563EB);

  // Overlay and shadow
  static const Color overlay = Color(0x66000000);
  static const Color shadow = Color(0xFF94A3B8);

  // Additional text
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  static const Color textOnSecondary = Color(0xFF202938);
  static const Color link = Color(0xFFF16722); // accent

  // Primary gradient – 3 shades of orange (app bars & buttons)
  static const Color primaryGradientStart = Color(0xFFFF8A4C); // light
  static const Color primaryGradientCenter = Color(0xFFF16722); // brand
  static const Color primaryGradientEnd = Color(0xFFD4500E); // dark
  static const Color primaryGradientWhite = Color(0x00F16722);
}
