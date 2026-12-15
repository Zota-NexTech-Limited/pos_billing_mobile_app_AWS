import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:pos_billing/helper/config.dart';

/// Basic rooted (Android) / jailbroken (iOS) device check.
///
/// Enforced only in release / profile builds of the normal phone app. Skipped on the Paytm
/// all-in-one machine (Config.isForPaytmDevice) – that is a managed device whose firmware may
/// ship root tools, and blocking it would stop billing.
///
/// This is a deterrent, not a guarantee: a determined attacker can hide root. The real
/// protection is the server checking every payment, discount and permission.
class DeviceIntegrity {
  DeviceIntegrity._();

  static const _androidPaths = [
    '/system/app/Superuser.apk',
    '/system/xbin/su',
    '/system/bin/su',
    '/sbin/su',
    '/su/bin/su',
    '/system/sd/xbin/su',
    '/system/bin/failsafe/su',
    '/data/local/su',
    '/data/local/bin/su',
    '/data/local/xbin/su',
    '/system/xbin/daemonsu',
    '/sbin/.magisk',
    '/data/adb/magisk',
    '/cache/.disable_magisk',
  ];

  static const _iosPaths = [
    '/Applications/Cydia.app',
    '/Applications/Sileo.app',
    '/Library/MobileSubstrate/MobileSubstrate.dylib',
    '/bin/bash',
    '/usr/sbin/sshd',
    '/etc/apt',
    '/private/var/lib/apt/',
    '/var/jb',
  ];

  /// true when the check applies to this build and the device looks rooted / jailbroken.
  static bool get shouldBlock {
    if (kDebugMode || Config.isForPaytmDevice) return false;
    return isCompromised();
  }

  static bool isCompromised() {
    try {
      if (Platform.isAndroid) return _anyExists(_androidPaths);
      if (Platform.isIOS) return _anyExists(_iosPaths) || _canWriteOutsideSandbox();
    } catch (_) {}
    return false;
  }

  static bool _anyExists(List<String> paths) {
    for (final p in paths) {
      try {
        if (File(p).existsSync() || Directory(p).existsSync()) return true;
      } catch (_) {}
    }
    return false;
  }

  /// A normal iOS app can't write to /private; a jailbroken one often can.
  static bool _canWriteOutsideSandbox() {
    final f = File('/private/pos_jb_check.txt');
    try {
      f.writeAsStringSync('x');
      f.deleteSync();
      return true;
    } catch (_) {
      return false;
    }
  }
}
