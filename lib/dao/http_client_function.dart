import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:pos_billing/helper/config.dart';
import 'package:pos_billing/helper/session_store.dart';

/// The single HTTP client every API call goes through (see ApiClient).
class CustomHttpClient {
  CustomHttpClient._();

  static http.Client? _client;

  static http.Client get client {
    _client ??= _createClient();
    return _client!;
  }

  static http.Client _createClient() {
    // Self-signed certificates are accepted in debug builds only (local / staging servers).
    // Release builds always verify the certificate, so traffic can't be intercepted.
    final httpClient = HttpClient()
      ..badCertificateCallback = (cert, host, port) => kDebugMode;

    return _SessionAwareClient(IOClient(httpClient));
  }

  static void close() {
    _client?.close();
    _client = null;
  }
}

/// Watches every response from our API: a 401 (token expired / revoked) signs the user out
/// and sends them back to login – same as the web's axios interceptor. Login itself is skipped
/// (a wrong password is also a 401 there).
class _SessionAwareClient extends http.BaseClient {
  final http.Client _inner;

  _SessionAwareClient(this._inner);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    if (response.statusCode == 401 &&
        request.url.toString().startsWith(Config.url) &&
        !request.url.path.endsWith('/auth/login')) {
      SessionStore.notifyExpired();
    }
    return response;
  }

  @override
  void close() => _inner.close();
}
