import 'package:pos_billing/helper/config.dart';
import 'package:pos_billing/helper/jwt_helper.dart';

/// Who is logged in and which store (warehouse) they bill from.
///
/// Both come from the access token until login stores them in [Config]:
///   sub → user id (created_by / updated_by)
///   wid → active warehouse id (every POS call is scoped to it)
class AppSession {
  static String get warehouseId {
    if (Config.warehouseId.isNotEmpty) return Config.warehouseId;
    return JwtHelper.warehouseId(Config.accessToken) ?? '';
  }

  static String get userId {
    if (Config.userId.isNotEmpty) return Config.userId;
    // Same fallback the web app uses when no user id is known.
    return JwtHelper.userId(Config.accessToken) ?? warehouseId;
  }
}
