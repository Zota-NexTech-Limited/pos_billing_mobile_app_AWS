import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/api_client.dart';

class WarehouseDao {
  /// GET /warehouse/code/:code
  Future<http.Response> getWarehouseByCode({required String warehouseCode}) {
    return ApiClient.get(
      'getWarehouseByCode',
      ApiClient.uri('/warehouse/code/${Uri.encodeComponent(warehouseCode)}'),
    );
  }

  /// GET /warehouse/:id
  Future<http.Response> getWarehouseById({required String warehouseId}) {
    return ApiClient.get(
      'getWarehouseById',
      ApiClient.uri('/warehouse/$warehouseId'),
    );
  }
}
