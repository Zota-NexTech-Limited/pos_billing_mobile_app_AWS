import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/api_client.dart';

class PartyDao {
  /// GET /parties?party_type&limit&offset (party_type left out when empty)
  Future<http.Response> getPartyList({
    String partyType = '',
    required int limit,
    required int offset,
  }) {
    return ApiClient.get(
      'getPartyList',
      ApiClient.uri('/parties', {
        if (partyType.isNotEmpty) 'party_type': partyType,
        'limit': '$limit',
        'offset': '$offset',
      }),
    );
  }

  /// GET /parties/search?name&party_type&limit&offset
  /// Search and filters run on the server; empty values are left out of the query.
  Future<http.Response> searchParties({
    String name = '',
    String partyType = '',
    required int limit,
    required int offset,
  }) {
    return ApiClient.get(
      'searchParties',
      ApiClient.uri('/parties/search', {
        if (name.isNotEmpty) 'name': name,
        if (partyType.isNotEmpty) 'party_type': partyType,
        'limit': '$limit',
        'offset': '$offset',
      }),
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
