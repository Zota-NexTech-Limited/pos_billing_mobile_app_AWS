import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pos_billing/helper/app_log.dart';
import 'package:pos_billing/helper/config.dart';
import 'package:pos_billing/models/auth/auth_session_model.dart';
import 'package:pos_billing/helper/po_cart_store.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/grn_repository.dart';
import 'package:pos_billing/repository/purchase_order_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the signed-in session on the device and mirrors it into [Config]
/// (every DAO reads Config.accessToken / userId / warehouseId).
///
/// The session (it carries the access token) is kept in encrypted storage – Android Keystore /
/// iOS Keychain via flutter_secure_storage – never in plain SharedPreferences.
class SessionStore {
  static const _key = 'auth_session';

  /// Set in SharedPreferences on first run. iOS Keychain entries survive an uninstall, so when
  /// this flag is missing (fresh install) any old session in secure storage is wiped.
  static const _installedKey = 'app_installed';

  /// Account → "Use Paytm machine for Card / UPI" (Config.isPaytmOnlineConnect), kept until
  /// logout.
  static const _paytmOnlineConnectKey = 'paytm_online_connect';

  /// Saves the Paytm machine switch and updates [Config.isPaytmOnlineConnect].
  static Future<void> setPaytmOnlineConnect(bool value) async {
    Config.isPaytmOnlineConnect = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_paytmOnlineConnectKey, value);
    } catch (e) {
      AppLog.d('Saving Paytm switch failed: $e');
    }
  }

  static const FlutterSecureStorage _secure = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );

  static Future<String?> _readSecure() async {
    try {
      return await _secure.read(key: _key);
    } catch (e) {
      // Keystore entry unreadable (e.g. lock screen changed) – treat as signed out.
      AppLog.d('Secure storage read failed: $e');
      await _deleteSecure();
      return null;
    }
  }

  static Future<void> _writeSecure(String value) async {
    try {
      await _secure.write(key: _key, value: value);
    } catch (e) {
      AppLog.d('Secure storage write failed: $e');
    }
  }

  static Future<void> _deleteSecure() async {
    try {
      await _secure.delete(key: _key);
    } catch (_) {}
  }

  static AuthSessionModel? current;

  /// Fired when any API answers 401 (token expired / revoked) – the app goes back to login.
  static final StreamController<void> _expired =
      StreamController<void>.broadcast();
  static Stream<void> get onExpired => _expired.stream;
  static void notifyExpired() {
    if (current != null) _expired.add(null);
  }

  /// [persist] = "Keep me signed in". When false the session lives only until the app is closed.
  static Future<void> save(AuthSessionModel s, {bool persist = true}) async {
    apply(s);
    // a new login starts with the Paytm machine switch off
    await setPaytmOnlineConnect(false);
    if (persist) {
      await _writeSecure(jsonEncode(s.toJson()));
    } else {
      await _deleteSecure();
    }
  }

  /// Update the stored copy only if one is stored (keeps the "Keep me signed in" choice).
  static Future<void> update(AuthSessionModel s) async {
    apply(s);
    if (await _readSecure() != null) await _writeSecure(jsonEncode(s.toJson()));
  }

  static Future<AuthSessionModel?> load() async {
    final prefs = await SharedPreferences.getInstance();

    // Fresh install: drop anything an earlier install left in the iOS Keychain.
    if (!(prefs.getBool(_installedKey) ?? false)) {
      await _deleteSecure();
      await prefs.setBool(_installedKey, true);
    }

    // One-time move: older versions kept the session in plain SharedPreferences.
    final legacy = prefs.getString(_key);
    if (legacy != null) {
      await prefs.remove(_key);
      if (legacy.isNotEmpty) await _writeSecure(legacy);
    }

    final raw = await _readSecure();
    if (raw == null || raw.isEmpty) return null;
    try {
      final s = AuthSessionModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      if (s.token.isEmpty) return null;
      apply(s);
      Config.isPaytmOnlineConnect = prefs.getBool(_paytmOnlineConnectKey) ?? false;
      return s;
    } catch (_) {
      await _deleteSecure();
      return null;
    }
  }

  static Future<void> clear() async {
    current = null;
    BillingRepository.instance.clearCaches();
    PurchaseOrderRepository.instance.clearCaches();
    GrnRepository.instance.clearCaches();
    PoCartStore.instance.reset();
    Config.accessToken = '';
    Config.userId = '';
    Config.userName = '';
    Config.userEmail = '';
    Config.userPhoneNumber = '';
    Config.userRole = '';
    Config.warehouseId = '';
    Config.warehouseName = '';
    Config.warehouseCode = '';
    Config.isPaytmOnlineConnect = false;
    await _deleteSecure();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key); // legacy plain copy, if any
    await prefs.remove(_paytmOnlineConnectKey);
  }

  static void apply(AuthSessionModel s) {
    final prev = current;
    if (prev != null &&
        (prev.userId != s.userId ||
            prev.activeWarehouseId != s.activeWarehouseId)) {
      BillingRepository.instance.clearCaches();
      PurchaseOrderRepository.instance.clearCaches();
      GrnRepository.instance.clearCaches();
      PoCartStore.instance.reset();
    }
    current = s;
    Config.accessToken = 'Bearer ${s.token}';
    Config.userId = s.userId;
    Config.userName = s.fullName;
    Config.userEmail = s.email;
    Config.userPhoneNumber = s.phone;
    Config.userRole = s.roleName;
    Config.warehouseId = s.activeWarehouseId;
    Config.warehouseName = s.warehouseName;
    Config.warehouseCode = s.warehouseCode;
  }
}
