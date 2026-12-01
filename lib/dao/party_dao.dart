import 'dart:convert';

import 'package:pos_billing/dao/http_client_function.dart';
import 'package:pos_billing/helper/config.dart';

class PartyDao {
  Future getPartyList({
    required int limit,
    required int offset,
  }) async {
    var url = '${Config.url}/parties?limit=$limit&offset=$offset';

    print("----------Dao 1----------");

    final response = await CustomHttpClient.client.get(
      Uri.parse(url),
      headers: Config.authHeaders(),
    );

    print("----------Dao 2-----------");

    print("getPartyList  Response Status Code : ${response.statusCode}");
    print("limit--------------------------------------------$limit");
    print("offset--------------------------------------------$offset");
    print("getPartyList  Response body : ${response.body}");

    print("----------Dao 3-----------");

    return response;
  }

  Future createParty({
    required Map<String, dynamic> body,
  }) async {
    var url = '${Config.url}/parties';

    print("----------Dao 1----------");
    print("createParty  Request body : ${jsonEncode(body)}");

    final response = await CustomHttpClient.client.post(
      Uri.parse(url),
      headers: Config.authHeaders(),
      body: jsonEncode(body),
    );

    print("----------Dao 2-----------");

    print("createParty  Response Status Code : ${response.statusCode}");
    print("createParty  Response body : ${response.body}");

    print("----------Dao 3-----------");

    return response;
  }

  Future getPartyByCode({
    required String partyCode,
  }) async {
    var url = '${Config.url}/parties/code/${Uri.encodeComponent(partyCode)}';

    print("----------Dao 1----------");

    final response = await CustomHttpClient.client.get(
      Uri.parse(url),
      headers: Config.authHeaders(),
    );

    print("----------Dao 2-----------");

    print("getPartyByCode  Response Status Code : ${response.statusCode}");
    print("getPartyByCode  Response body : ${response.body}");

    print("----------Dao 3-----------");

    return response;
  }

  Future updateParty({
    required String partyId,
    required Map<String, dynamic> body,
  }) async {
    var url = '${Config.url}/parties/$partyId';

    print("----------Dao 1----------");
    print("updateParty  Request body : ${jsonEncode(body)}");

    final response = await CustomHttpClient.client.patch(
      Uri.parse(url),
      headers: Config.authHeaders(),
      body: jsonEncode(body),
    );

    print("----------Dao 2-----------");

    print("updateParty  Response Status Code : ${response.statusCode}");
    print("updateParty  Response body : ${response.body}");

    print("----------Dao 3-----------");

    return response;
  }
}
