import 'package:flutter/material.dart';

/// Single source of truth for spacing / radius in the whole app.
/// Use these instead of hard-coded numbers so every screen looks consistent.
///
///   xxs 4  – icon ↔ text, tiny gaps
///   xs  8  – gap inside a component (chip spacing, label ↔ value)
///   sm  12 – gap between components (card ↔ card, field ↔ field)
///   md  16 – screen side padding, card inner padding
///   lg  24 – section gap
class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;

  // Radius
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusXl = 24;

  // Heights
  static const double fieldHeight = 46;

  /// Space left at the bottom of scroll views so the floating nav bar doesn't cover content.
  static const double bottomNavSpace = 100;

  // Common paddings
  static const EdgeInsets screen = EdgeInsets.symmetric(horizontal: md);
  static const EdgeInsets card = EdgeInsets.all(md);
  static const EdgeInsets list = EdgeInsets.fromLTRB(
    md,
    md,
    md,
    bottomNavSpace,
  );

  // Gaps
  static const SizedBox gapXxs = SizedBox(width: xxs, height: xxs);
  static const SizedBox gapXs = SizedBox(width: xs, height: xs);
  static const SizedBox gapSm = SizedBox(width: sm, height: sm);
  static const SizedBox gapMd = SizedBox(width: md, height: md);
  static const SizedBox gapLg = SizedBox(width: lg, height: lg);
}
