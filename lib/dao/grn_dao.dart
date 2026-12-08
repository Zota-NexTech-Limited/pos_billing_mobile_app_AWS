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

  /// POST /purchase/receipts/from-po – creates a DRAFT; lines name their PO line (item + unit
  /// come from it). Confirm it with [saveDraft].
  Future<http.Response> createFromPo({required Map<String, dynamic> body}) {
    return _post('createReceiptFromPo', '/purchase/receipts/from-po', body);
  }

  /// POST /purchase/receipts – standalone DRAFT: the vendor is sent and lines name item +
  /// unit. Confirm it with [saveDraft].
  Future<http.Response> createStandalone({required Map<String, dynamic> body}) {
    return _post('createReceipt', '/purchase/receipts', body);
  }

  /// POST /purchase/receipts/from-sales-invoice – drafts a receipt from the supplying store's
  /// sales invoice → { receipt, receiptLines, poId }.
  Future<http.Response> createFromSalesInvoice({required Map<String, dynamic> body}) {
    return _post('createReceiptFromSalesInvoice', '/purchase/receipts/from-sales-invoice', body);
  }

  /// GET /warehouse/code/{code} – the supplying store, looked up by its code.
  Future<http.Response> getWarehouseByCode({required String code}) {
    return _get('getWarehouseByCode', '/warehouse/code/${Uri.encodeComponent(code)}', const {});
  }

  /// GET /inventory/batches/:id – [sourceWarehouseId] reads a batch that still lives in the
  /// supplying store (a sales-invoice draft's batch isn't copied here until it's confirmed).
  Future<http.Response> getBatch({
    required String batchId,
    required String warehouseId,
    String sourceWarehouseId = '',
  }) {
    return _get('getBatch', '/inventory/batches/$batchId', {
      'warehouse_id': warehouseId,
      if (sourceWarehouseId.isNotEmpty) 'source_warehouse_id': sourceWarehouseId,
    });
  }

  /// PATCH /purchase/receipts/:id – edits a DRAFT receipt. For a sales-invoice draft,
  /// `lines` corrects EVERY draft line ({ pr_line_id, location_id, quantity, rejected_quantity });
  /// this is the only place a draft's lines change.
  Future<http.Response> updateDraft({
    required String receiptId,
    required Map<String, dynamic> body,
  }) {
    return ApiClient.patch(
      'updatePurchaseReceipt',
      ApiClient.uri('/purchase/receipts/$receiptId'),
      body,
    );
  }

  /// POST /purchase/receipts/:id/save { warehouse_id, updated_by } – confirms a draft receipt
  /// exactly as it stands (every create – PO, standalone, sales invoice – makes a draft).
  Future<http.Response> saveDraft({
    required String receiptId,
    required Map<String, dynamic> body,
  }) {
    return _post('savePurchaseReceipt', '/purchase/receipts/$receiptId/save', body);
  }

  /// POST /purchase/receipts/:id/void – NOT in the current API (no way to discard a draft);
  /// kept only so older code compiles. Don't call it.
  Future<http.Response> voidReceipt({
    required String receiptId,
    required Map<String, dynamic> body,
  }) {
    return _post('voidPurchaseReceipt', '/purchase/receipts/$receiptId/void', body,
        query: {'pr_id': receiptId});
  }

  /// POST /purchase/returns – a draft purchase return against a confirmed receipt.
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
