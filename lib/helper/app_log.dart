import 'package:flutter/foundation.dart';

/// Debug-only logging. Release builds write nothing to the device log, so request bodies,
/// tokens and customer details never leak through logcat / the console.
class AppLog {
  AppLog._();

  static void d(Object? message) {
    if (kDebugMode) debugPrint('$message');
  }
}
