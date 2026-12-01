import 'package:pos_billing/dao/http_client_function.dart';
import 'package:pos_billing/helper/config.dart';

class AddressDao {
  Future getAddressByPincode(
      {
        required String pinCode,
      }) async {
    var url = 'https://api.postalpincode.in/pincode/$pinCode';
    print("----------Dao 1----------");

    // Public API – send plain headers, NOT authHeaders (don't leak our token to a 3rd party).
    final response = await CustomHttpClient.client.get(Uri.parse(url),
      headers: Config.headers(),
    );

    print("----------Dao 2-----------");

    print("get Address By Pincode Response Status Code : ${response.statusCode}");
    print("get Address By Pincode Response body : ${response.body}");

    print("----------Dao 3-----------");

    return response;
  }
}
