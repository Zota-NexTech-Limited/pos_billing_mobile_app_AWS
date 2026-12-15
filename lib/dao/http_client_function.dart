import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:pos_billing/helper/config.dart';
import 'package:pos_billing/helper/session_store.dart';
import 'package:pos_billing/helper/trusted_roots.dart';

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
    final publicClient = HttpClient()
      ..badCertificateCallback = (cert, host, port) => kDebugMode;

    // Our own API: in release / profile builds only the pinned AWS roots are trusted
    // (see TrustedRoots). Debug builds keep the normal client for local / staging servers.
    final HttpClient apiClient;
    if (kDebugMode) {
      apiClient = publicClient;
    } else {
      final context = SecurityContext(withTrustedRoots: false)
        ..setTrustedCertificatesBytes(utf8.encode(TrustedRoots.pem));
      apiClient = HttpClient(context: context)
        ..badCertificateCallback = (cert, host, port) => false;
    }

    return _SessionAwareClient(
      api: IOClient(apiClient),
      public: identical(apiClient, publicClient) ? null : IOClient(publicClient),
    );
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
  final http.Client _api; // pinned – our API host
  final http.Client? _public; // normal – third-party APIs (pincode, IFSC); null = same as _api

  _SessionAwareClient({required http.Client api, http.Client? public})
    : _api = api,
      _public = public;

  static final String _apiHost = Uri.parse(Config.url).host;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final isOurApi = request.url.host == _apiHost;
    final inner = isOurApi ? _api : (_public ?? _api);
    final response = await inner.send(request);
    final path = request.url.path;
    if (response.statusCode == 401 &&
        request.url.toString().startsWith(Config.url) &&
        !path.endsWith('/auth/login')) {
      SessionStore.notifyExpired();
    }
    return response;
  }

  @override
  void close() {
    _api.close();
    _public?.close();
  }
}
