import 'package:pos_billing/dao/http_client_function.dart';
import 'package:pos_billing/helper/config.dart';

class WarehouseDao {
  Future getWarehouseByCode({
    required String warehouseCode,
  }) async {
    var url = '${Config.url}/warehouse/code/${Uri.encodeComponent(warehouseCode)}';

    print("----------Dao 1----------");

    final response = await CustomHttpClient.client.get(
      Uri.parse(url),
      headers: Config.authHeaders(),
    );

    print("----------Dao 2-----------");

    print("getWarehouseByCode  Response Status Code : ${response.statusCode}");
    print("getWarehouseByCode  Response body : ${response.body}");

    print("----------Dao 3-----------");

    return response;
  }

  Future getWarehouseById({
    required String warehouseId,
  }) async {
    var url = '${Config.url}/warehouse/$warehouseId';

    print("----------Dao 1----------");

    final response = await CustomHttpClient.client.get(
      Uri.parse(url),
      headers: Config.authHeaders(),
    );

    print("----------Dao 2-----------");

    print("getWarehouseById  Response Status Code : ${response.statusCode}");
    print("getWarehouseById  Response body : ${response.body}");

    print("----------Dao 3-----------");

    return response;
  }
}
