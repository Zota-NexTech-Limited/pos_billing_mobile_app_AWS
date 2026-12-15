import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Blocks screenshots, screen recording and the recent-apps preview (Android FLAG_SECURE)
/// while [child] is on screen. Used for screens that show customer banking, patient,
/// insurance and family details.
///
/// Nested / stacked secure screens are counted, so the flag stays on until the last one closes.
/// iOS has no equivalent of FLAG_SECURE; there this widget does nothing.
class SecureScreen extends StatefulWidget {
  final Widget child;

  const SecureScreen({super.key, required this.child});

  @override
  State<SecureScreen> createState() => _SecureScreenState();
}

class _SecureScreenState extends State<SecureScreen> {
  static const MethodChannel _channel = MethodChannel('app_security');
  static int _open = 0;

  static Future<void> _set(bool secure) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('setSecure', {'secure': secure});
    } catch (_) {
      // not available (tests, other platforms) – nothing to do
    }
  }

  @override
  void initState() {
    super.initState();
    if (_open++ == 0) _set(true);
  }

  @override
  void dispose() {
    if (--_open == 0) _set(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
