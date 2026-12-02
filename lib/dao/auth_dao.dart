import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/http_client_function.dart';
import 'package:pos_billing/helper/config.dart';

/// Same auth APIs as the web app.
class AuthDao {
  /// POST /auth/login – { email, password, warehouse_code? } (no auth header).
  /// Leave warehouse_code out for a back-office login covering all assigned warehouses.
  Future<http.Response> login({required String email, required String password, String? warehouseCode}) async {
    final url = Uri.parse('${Config.url}/auth/login');
    final body = {
      'email': email,
      'password': password,
      if (warehouseCode != null && warehouseCode.isNotEmpty) 'warehouse_code': warehouseCode,
    };

    print("----------Dao 1----------");
    print("login  Request body : ${jsonEncode({...body, 'password': '••••'})}");
    final response = await CustomHttpClient.client.post(url, headers: Config.headers(), body: jsonEncode(body));
    print("----------Dao 2-----------");
    print("login  Response Status Code : ${response.statusCode}");
    print("----------Dao 3-----------");
    return response;
  }

  /// GET /auth/me – checks a saved token is still valid and refreshes the user.
  Future<http.Response> me() async {
    final url = Uri.parse('${Config.url}/auth/me');
    print("----------Dao 1----------");
    final response = await CustomHttpClient.client.get(url, headers: Config.authHeaders());
    print("----------Dao 2-----------");
    print("me  Response Status Code : ${response.statusCode}");
    print("me  Response body : ${response.body}");
    print("----------Dao 3-----------");
    return response;
  }
}
