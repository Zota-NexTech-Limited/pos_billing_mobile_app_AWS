import 'dart:async';
import 'dart:convert';

import 'package:pos_billing/helper/config.dart';
import 'package:pos_billing/models/auth/auth_session_model.dart';
import 'package:pos_billing/helper/po_cart_store.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/grn_repository.dart';
import 'package:pos_billing/repository/purchase_order_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the signed-in session on the device and mirrors it into [Config]
/// (every DAO reads Config.accessToken / userId / warehouseId).
class SessionStore {
  static const _key = 'auth_session';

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
    final prefs = await SharedPreferences.getInstance();
    if (persist) {
      await prefs.setString(_key, jsonEncode(s.toJson()));
    } else {
      await prefs.remove(_key);
    }
  }

  /// Update the stored copy only if one is stored (keeps the "Keep me signed in" choice).
  static Future<void> update(AuthSessionModel s) async {
    apply(s);
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_key))
      await prefs.setString(_key, jsonEncode(s.toJson()));
  }

  static Future<AuthSessionModel?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final s = AuthSessionModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      if (s.token.isEmpty) return null;
      apply(s);
      return s;
    } catch (_) {
      await prefs.remove(_key);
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
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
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
