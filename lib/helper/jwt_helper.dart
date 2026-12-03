import 'dart:convert';

/// Reads values from the JWT access token (no verification – display / ids only).
class JwtHelper {
  static Map<String, dynamic> payload(String token) {
    try {
      final raw = token.replaceFirst('Bearer ', '').trim();
      final parts = raw.split('.');
      if (parts.length != 3) return {};
      final decoded = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );
      final map = jsonDecode(decoded);
      return map is Map<String, dynamic> ? map : {};
    } catch (_) {
      return {};
    }
  }

  /// Logged-in user id (`sub` claim) – used for created_by / updated_by.
  static String? userId(String token) => payload(token)['sub']?.toString();

  /// Active warehouse / store id (`wid` claim) – every POS call is scoped to it.
  static String? warehouseId(String token) => payload(token)['wid']?.toString();
}
