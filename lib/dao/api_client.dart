import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/http_client_function.dart';
import 'package:pos_billing/helper/app_log.dart';
import 'package:pos_billing/helper/config.dart';

/// The one place every DAO sends its HTTP calls through.
///
/// * [auth] – our APIs get `Config.authHeaders()`; public third-party APIs (pincode, IFSC)
///   and login get the plain `Config.headers()` so the token is never sent to them.
/// * Requests and responses are logged in debug builds only – release builds never write
///   request bodies, tokens or customer data to the device log.
class ApiClient {
  ApiClient._();

  /// `${Config.url}$path`, with [query] when it isn't empty.
  static Uri uri(String path, [Map<String, String> query = const {}]) {
    final base = Uri.parse('${Config.url}$path');
    return query.isEmpty ? base : base.replace(queryParameters: query);
  }

  static Future<http.Response> get(String name, Uri url, {bool auth = true}) =>
      send(name, 'GET', url, auth: auth);

  static Future<http.Response> post(
    String name,
    Uri url,
    Map<String, dynamic> body, {
    bool auth = true,
    Map<String, dynamic>? loggedBody,
    bool logResponseBody = true,
  }) => send(
    name,
    'POST',
    url,
    body: body,
    auth: auth,
    loggedBody: loggedBody,
    logResponseBody: logResponseBody,
  );

  static Future<http.Response> patch(
    String name,
    Uri url,
    Map<String, dynamic> body,
  ) => send(name, 'PATCH', url, body: body);

  static Future<http.Response> put(
    String name,
    Uri url,
    Map<String, dynamic> body,
  ) => send(name, 'PUT', url, body: body);

  static Future<http.Response> delete(String name, Uri url) =>
      send(name, 'DELETE', url);

  /// [loggedBody] replaces [body] in the debug log (e.g. login, with the password masked);
  /// [logResponseBody] = false keeps a response that carries a token out of the log.
  static Future<http.Response> send(
    String name,
    String method,
    Uri url, {
    Map<String, dynamic>? body,
    bool auth = true,
    Map<String, dynamic>? loggedBody,
    bool logResponseBody = true,
  }) async {
    final headers = auth ? Config.authHeaders() : Config.headers();
    final encoded = body == null ? null : jsonEncode(body);
    if (body != null)
      _log(
        '$name  Request body : ${loggedBody == null ? encoded : jsonEncode(loggedBody)}',
      );

    final client = CustomHttpClient.client;
    final http.Response response = switch (method) {
      'POST' => await client.post(url, headers: headers, body: encoded),
      'PATCH' => await client.patch(url, headers: headers, body: encoded),
      'PUT' => await client.put(url, headers: headers, body: encoded),
      'DELETE' => await client.delete(url, headers: headers),
      _ => await client.get(url, headers: headers),
    };

    _log('url : ${url}');
    _log('$name  Response Status Code : ${response.statusCode}');
    if (logResponseBody) _log('$name  Response body : ${response.body}');
    return response;
  }

  static void _log(String message) => AppLog.d(message);
}
