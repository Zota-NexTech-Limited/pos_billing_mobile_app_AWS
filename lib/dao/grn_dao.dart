import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/api_client.dart';

/// Every API the Goods Receipt Note (GRN) screens call – the same endpoints the zota web
/// Goods Receipt Note page uses.
class GrnDao {
  ///****************************************************
  /// Goods receipts

  /// GET /purchase/receipts – only warehouse_id / limit / offset are accepted (any other
  /// query key is a 400), so filters are applied on the phone.
  Future<http.Response> getReceipts({
    required String warehouseId,
    required int limit,
    required int offset,
  }) {
    return _get('getPurchaseReceipts', '/purchase/receipts', {
      'warehouse_id': warehouseId,
      'limit': '$limit',
      'offset': '$offset',
    });
  }

  /// GET /purchase/receipts/:id → { receipt, lines }
  Future<http.Response> getReceipt({
    required String receiptId,
    required String warehouseId,
  }) {
    return _get('getPurchaseReceipt', '/purchase/receipts/$receiptId', {
      'warehouse_id': warehouseId,
    });
  }

  /// POST /purchase/receipts/from-po – lines name their PO line (item + unit come from it).
  Future<http.Response> createFromPo({required Map<String, dynamic> body}) {
    return _post('createReceiptFromPo', '/purchase/receipts/from-po', body);
  }

  /// POST /purchase/receipts – standalone: the vendor is sent and lines name item + unit.
  Future<http.Response> createStandalone({required Map<String, dynamic> body}) {
    return _post('createReceipt', '/purchase/receipts', body);
  }

  /// POST /purchase/receipts/:id/save – confirms a draft receipt (sales-invoice path).
  Future<http.Response> saveDraft({
    required String receiptId,
    required Map<String, dynamic> body,
  }) {
    return _post('savePurchaseReceipt', '/purchase/receipts/$receiptId/save', body);
  }

  /// POST /purchase/receipts/:id/void – discards a draft receipt.
  Future<http.Response> voidReceipt({
    required String receiptId,
    required Map<String, dynamic> body,
  }) {
    return _post('voidPurchaseReceipt', '/purchase/receipts/$receiptId/void', body,
        query: {'pr_id': receiptId});
  }

  /// POST /purchase/returns – the draft return for shortage / damaged units.
  Future<http.Response> createPurchaseReturn({required Map<String, dynamic> body}) {
    return _post('createPurchaseReturn', '/purchase/returns', body);
  }

  ///****************************************************
  /// Purchase order being received

  /// GET /purchase/orders/:id → { order, lines } (lines carry their own id = po_line_id)
  Future<http.Response> getOrder({
    required String poId,
    required String warehouseId,
  }) {
    return _get('getPurchaseOrder', '/purchase/orders/$poId', {
      'warehouse_id': warehouseId,
    });
  }

  ///****************************************************
  /// Plumbing

  Future<http.Response> _get(
    String name,
    String path,
    Map<String, String> query,
  ) => ApiClient.get(name, ApiClient.uri(path, query));

  Future<http.Response> _post(
    String name,
    String path,
    Map<String, dynamic> body, {
    Map<String, String> query = const {},
  }) => ApiClient.post(name, ApiClient.uri(path, query), body);
}
