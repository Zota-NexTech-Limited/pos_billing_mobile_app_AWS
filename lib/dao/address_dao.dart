import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/api_client.dart';

class AddressDao {
  /// India Post pincode lookup. Public API – plain headers, never our token.
  Future<http.Response> getAddressByPincode({required String pinCode}) {
    return ApiClient.get(
      'getAddressByPincode',
      Uri.parse('https://api.postalpincode.in/pincode/$pinCode'),
      auth: false,
    );
  }
}
