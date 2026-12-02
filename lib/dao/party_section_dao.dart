import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/http_client_function.dart';
import 'package:pos_billing/helper/config.dart';

/// Party sub-resources, all under /parties/:partyId/<resource>:
///   contact-persons · bank-details · addresses · family-members · insurance-policies
///   patient-info · payment-term (PUT) · accounting (PUT)
class PartySectionDao {
  Future<http.Response> list({required String partyId, required String resource}) =>
      _send('GET', '/parties/$partyId/$resource');

  Future<http.Response> create({required String partyId, required String resource, required Map<String, dynamic> body}) =>
      _send('POST', '/parties/$partyId/$resource', body: body);

  Future<http.Response> update({
    required String partyId,
    required String resource,
    required String id,
    required Map<String, dynamic> body,
  }) =>
      _send('PATCH', '/parties/$partyId/$resource/$id', body: body);

  Future<http.Response> delete({required String partyId, required String resource, required String id}) =>
      _send('DELETE', '/parties/$partyId/$resource/$id');

  /// Single-record sections (payment-term, accounting) are written with PUT.
  Future<http.Response> put({required String partyId, required String resource, required Map<String, dynamic> body}) =>
      _send('PUT', '/parties/$partyId/$resource', body: body);

  /// IFSC → bank / branch (Razorpay's free public IFSC API, same as the web). No auth header.
  Future<http.Response> lookupIfsc(String code) {
    return CustomHttpClient.client.get(Uri.parse('https://ifsc.razorpay.com/$code'), headers: Config.headers());
  }

  Future<http.Response> _send(String method, String path, {Map<String, dynamic>? body}) async {
    final url = Uri.parse('${Config.url}$path');
    final name = '$method $path';
    print("----------Dao 1----------");
    if (body != null) print("$name  Request body : ${jsonEncode(body)}");

    final client = CustomHttpClient.client;
    final headers = Config.authHeaders();
    final encoded = body == null ? null : jsonEncode(body);
    final http.Response response = switch (method) {
      'POST' => await client.post(url, headers: headers, body: encoded),
      'PATCH' => await client.patch(url, headers: headers, body: encoded),
      'PUT' => await client.put(url, headers: headers, body: encoded),
      'DELETE' => await client.delete(url, headers: headers),
      _ => await client.get(url, headers: headers),
    };

    print("----------Dao 2-----------");
    print("$name  Response Status Code : ${response.statusCode}");
    print("$name  Response body : ${response.body}");
    print("----------Dao 3-----------");
    return response;
  }
}
