import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

class CustomHttpClient {
  static http.Client? _client;

  static http.Client get client {
    _client ??= _createClient();
    return _client!;
  }

  static http.Client _createClient() {
    final httpClient = HttpClient()
      ..badCertificateCallback = (cert, host, port) => true; // allow self-signed certs

    return IOClient(httpClient);
  }

  static void close() {
    _client?.close();
    _client = null;
  }
}
