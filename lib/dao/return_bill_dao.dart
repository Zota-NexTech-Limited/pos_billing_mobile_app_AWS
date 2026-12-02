import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/http_client_function.dart';
import 'package:pos_billing/helper/config.dart';

/// Return Bill = POS credit note, always created against a completed bill.
class ReturnBillDao {
  /// GET /pos/credit-notes – optionally only the ones for one bill (pos_sale_id).
  Future<http.Response> getCreditNotes({
    required String warehouseId,
    int limit = 100,
    int offset = 0,
    String? posSaleId,
  }) async {
    final url = Uri.parse('${Config.url}/pos/credit-notes').replace(queryParameters: {
      'warehouse_id': warehouseId,
      'limit': '$limit',
      'offset': '$offset',
      if (posSaleId != null) 'pos_sale_id': posSaleId,
    });

    print("----------Dao 1----------");
    final response = await CustomHttpClient.client.get(url, headers: Config.authHeaders());
    print("----------Dao 2-----------");
    print("getCreditNotes  Response Status Code : ${response.statusCode}");
    print("getCreditNotes  Response body : ${response.body}");
    print("----------Dao 3-----------");
    return response;
  }

  /// GET /pos/credit-notes/:id → { creditNote, lines, refunds }
  Future<http.Response> getCreditNoteById({required String id, required String warehouseId}) async {
    final url = Uri.parse('${Config.url}/pos/credit-notes/$id').replace(queryParameters: {'warehouse_id': warehouseId});

    print("----------Dao 1----------");
    final response = await CustomHttpClient.client.get(url, headers: Config.authHeaders());
    print("----------Dao 2-----------");
    print("getCreditNoteById  Response Status Code : ${response.statusCode}");
    print("getCreditNoteById  Response body : ${response.body}");
    print("----------Dao 3-----------");
    return response;
  }

  /// POST /pos/credit-notes
  Future<http.Response> createCreditNote({required Map<String, dynamic> body}) async {
    final url = Uri.parse('${Config.url}/pos/credit-notes');

    print("----------Dao 1----------");
    print("createCreditNote  Request body : ${jsonEncode(body)}");
    final response = await CustomHttpClient.client.post(url, headers: Config.authHeaders(), body: jsonEncode(body));
    print("----------Dao 2-----------");
    print("createCreditNote  Response Status Code : ${response.statusCode}");
    print("createCreditNote  Response body : ${response.body}");
    print("----------Dao 3-----------");
    return response;
  }

  /// POST /pos/credit-notes/:id/void
  Future<http.Response> voidCreditNote({required String id, required Map<String, dynamic> body}) async {
    final url = Uri.parse('${Config.url}/pos/credit-notes/$id/void');

    print("----------Dao 1----------");
    print("voidCreditNote  Request body : ${jsonEncode(body)}");
    final response = await CustomHttpClient.client.post(url, headers: Config.authHeaders(), body: jsonEncode(body));
    print("----------Dao 2-----------");
    print("voidCreditNote  Response Status Code : ${response.statusCode}");
    print("voidCreditNote  Response body : ${response.body}");
    print("----------Dao 3-----------");
    return response;
  }
}
