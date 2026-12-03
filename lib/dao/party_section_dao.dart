import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/api_client.dart';

/// Party sub-resources, all under /parties/:partyId/<resource>:
///   contact-persons · bank-details · addresses · family-members · insurance-policies
///   patient-info · payment-term (PUT) · accounting (PUT)
class PartySectionDao {
  Future<http.Response> list({
    required String partyId,
    required String resource,
  }) => _send('GET', '/parties/$partyId/$resource');

  Future<http.Response> create({
    required String partyId,
    required String resource,
    required Map<String, dynamic> body,
  }) => _send('POST', '/parties/$partyId/$resource', body: body);

  Future<http.Response> update({
    required String partyId,
    required String resource,
    required String id,
    required Map<String, dynamic> body,
  }) => _send('PATCH', '/parties/$partyId/$resource/$id', body: body);

  Future<http.Response> delete({
    required String partyId,
    required String resource,
    required String id,
  }) => _send('DELETE', '/parties/$partyId/$resource/$id');

  /// Single-record sections (payment-term, accounting) are written with PUT.
  Future<http.Response> put({
    required String partyId,
    required String resource,
    required Map<String, dynamic> body,
  }) => _send('PUT', '/parties/$partyId/$resource', body: body);

  /// IFSC → bank / branch (Razorpay's free public IFSC API, same as the web). No auth header.
  Future<http.Response> lookupIfsc(String code) {
    return ApiClient.get(
      'lookupIfsc',
      Uri.parse('https://ifsc.razorpay.com/$code'),
      auth: false,
    );
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) =>
      ApiClient.send('$method $path', method, ApiClient.uri(path), body: body);
}
