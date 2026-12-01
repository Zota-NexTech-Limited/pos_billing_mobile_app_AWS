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
}
