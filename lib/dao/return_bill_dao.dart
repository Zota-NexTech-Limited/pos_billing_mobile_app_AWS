import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/api_client.dart';

/// Return Bill = POS credit note, always created against a completed bill.
class ReturnBillDao {
  /// GET /pos/credit-notes – optionally only the ones for one bill (pos_sale_id).
  Future<http.Response> getCreditNotes({
    required String warehouseId,
    int limit = 100,
    int offset = 0,
    String? posSaleId,
  }) {
    return ApiClient.get(
      'getCreditNotes',
      ApiClient.uri('/pos/credit-notes', {
        'warehouse_id': warehouseId,
        'limit': '$limit',
        'offset': '$offset',
        if (posSaleId != null) 'pos_sale_id': posSaleId,
      }),
    );
  }

  /// GET /pos/credit-notes/:id → { creditNote, lines, refunds }
  Future<http.Response> getCreditNoteById({
    required String id,
    required String warehouseId,
  }) {
    return ApiClient.get(
      'getCreditNoteById',
      ApiClient.uri('/pos/credit-notes/$id', {'warehouse_id': warehouseId}),
    );
  }

  /// POST /pos/credit-notes
  Future<http.Response> createCreditNote({required Map<String, dynamic> body}) {
    return ApiClient.post(
      'createCreditNote',
      ApiClient.uri('/pos/credit-notes'),
      body,
    );
  }

  /// POST /pos/credit-notes/:id/void
  Future<http.Response> voidCreditNote({
    required String id,
    required Map<String, dynamic> body,
  }) {
    return ApiClient.post(
      'voidCreditNote',
      ApiClient.uri('/pos/credit-notes/$id/void'),
      body,
    );
  }
}
