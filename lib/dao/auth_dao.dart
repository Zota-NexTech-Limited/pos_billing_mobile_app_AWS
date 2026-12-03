import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/api_client.dart';

/// Same auth APIs as the web app.
class AuthDao {
  /// POST /auth/login – { email, password, warehouse_code? } (no auth header).
  Future<http.Response> login({
    required String email,
    required String password,
    String? warehouseCode,
  }) {
    final body = {
      'email': email,
      'password': password,
      if (warehouseCode != null && warehouseCode.isNotEmpty)
        'warehouse_code': warehouseCode,
    };
    return ApiClient.post(
      'login',
      ApiClient.uri('/auth/login'),
      body,
      auth: false,
      loggedBody: {...body, 'password': '••••'},
      logResponseBody: false, // carries the access token
    );
  }

  /// GET /auth/me – checks a saved token is still valid and refreshes the user.
  Future<http.Response> me() => ApiClient.get('me', ApiClient.uri('/auth/me'));
}
