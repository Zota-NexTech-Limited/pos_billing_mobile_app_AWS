import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/api_client.dart';

class PartyDao {
  /// GET /parties?limit&offset
  Future<http.Response> getPartyList({
    required int limit,
    required int offset,
  }) {
    return ApiClient.get(
      'getPartyList',
      ApiClient.uri('/parties', {'limit': '$limit', 'offset': '$offset'}),
    );
  }

  /// POST /parties
  Future<http.Response> createParty({required Map<String, dynamic> body}) {
    return ApiClient.post('createParty', ApiClient.uri('/parties'), body);
  }

  /// GET /parties/code/:code
  Future<http.Response> getPartyByCode({required String partyCode}) {
    return ApiClient.get(
      'getPartyByCode',
      ApiClient.uri('/parties/code/${Uri.encodeComponent(partyCode)}'),
    );
  }

  /// PATCH /parties/:id
  Future<http.Response> updateParty({
    required String partyId,
    required Map<String, dynamic> body,
  }) {
    return ApiClient.patch(
      'updateParty',
      ApiClient.uri('/parties/$partyId'),
      body,
    );
  }
}
