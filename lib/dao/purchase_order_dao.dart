import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/api_client.dart';

/// Every API the Purchase Order screens call – the same endpoints the zota web
/// Purchase Order, Min-Max Levels and Auto Replenishment pages use.
class PurchaseOrderDao {
  ///****************************************************
  /// Purchase orders

  /// GET /purchase/orders – only warehouse_id / limit / offset are accepted (any other
  /// query key is a 400), so filters are applied on the phone.
  Future<http.Response> getOrders({
    required String warehouseId,
    required int limit,
    required int offset,
  }) {
    return _get('getPurchaseOrders', '/purchase/orders', {
      'warehouse_id': warehouseId,
      'limit': '$limit',
      'offset': '$offset',
    });
  }

  /// GET /purchase/orders/:id/documents → { order, lines, receipts, invoices, … }
  Future<http.Response> getOrderDocuments({
    required String poId,
    required String warehouseId,
  }) {
    return _get('getPurchaseOrderDocuments', '/purchase/orders/$poId/documents', {
      'warehouse_id': warehouseId,
    });
  }

  /// POST /purchase/orders – creates the PO (status draft).
  Future<http.Response> createOrder({required Map<String, dynamic> body}) {
    return _post('createPurchaseOrder', '/purchase/orders', body);
  }

  /// POST /purchase/orders/:id/send – places the PO with the vendor (draft → sent).
  Future<http.Response> sendOrder({
    required String poId,
    required Map<String, dynamic> body,
  }) {
    return _post('sendPurchaseOrder', '/purchase/orders/$poId/send', body);
  }

  /// POST /purchase/orders/:id/cancel
  Future<http.Response> cancelOrder({
    required String poId,
    required Map<String, dynamic> body,
  }) {
    return _post('cancelPurchaseOrder', '/purchase/orders/$poId/cancel', body,
        query: {'po_id': poId});
  }

  ///****************************************************
  /// Min-max levels / replenishment

  /// GET /warehouse/replenishment-shortfalls – items below their min-max rule's min.
  /// data[] = { item_id, rule_id, current_qty, min_qty, max_qty, … } in base units,
  /// meta.in_flight[] = items already on an open PO / inbound transfer.
  Future<http.Response> getShortfalls({
    required String warehouseId,
    required int numDays,
  }) {
    return _get('getShortfalls', '/warehouse/replenishment-shortfalls', {
      'warehouse_ids': warehouseId,
      'num_days': '$numDays',
    });
  }

  /// GET /warehouse/:id/replenishment-rules – min / max (in days of cover), the preferred
  /// vendor (default_vendor_id) and the hub (source_warehouse_id) per item.
  Future<http.Response> getReplenishmentRules({required String warehouseId}) {
    return _get('getReplenishmentRules', '/warehouse/$warehouseId/replenishment-rules', {
      'active_only': 'true',
      'limit': '500',
    });
  }

  /// GET /warehouse/replenishment/average-sales – average daily sales per item (base units).
  Future<http.Response> getAverageSales({
    required String warehouseId,
    required int numDays,
  }) {
    return _get('getAverageSales', '/warehouse/replenishment/average-sales', {
      'warehouse_ids': warehouseId,
      'num_days': '$numDays',
    });
  }

  ///****************************************************
  /// Item browsing (PO item picker)

  /// GET /items – the full item list, paged; optional item_category / manufacturer_id.
  /// Used when nothing is typed in the search box.
  Future<http.Response> getItems({
    required int limit,
    required int offset,
    String category = '',
    String manufacturerId = '',
  }) {
    return _get('getItems', '/items', {
      'limit': '$limit',
      'offset': '$offset',
      if (category.isNotEmpty) 'item_category': category,
      if (manufacturerId.isNotEmpty) 'manufacturer_id': manufacturerId,
    });
  }

  /// GET /items/search – prefix search (ANDed): name OR code, plus molecule_name and
  /// manufacturer_name. With warehouse_id + channel=purchase, items this store may not buy
  /// are left out. Needs at least one of name / code / molecule_name / manufacturer_name.
  Future<http.Response> searchItems({
    required String warehouseId,
    required int limit,
    required int offset,
    String name = '',
    String code = '',
    String moleculeName = '',
    String manufacturerName = '',
  }) {
    return _get('searchPoItems', '/items/search', {
      if (name.isNotEmpty) 'name': name,
      if (code.isNotEmpty) 'code': code,
      if (moleculeName.isNotEmpty) 'molecule_name': moleculeName,
      if (manufacturerName.isNotEmpty) 'manufacturer_name': manufacturerName,
      'warehouse_id': warehouseId,
      'channel': 'purchase',
      'limit': '$limit',
      'offset': '$offset',
    });
  }

  /// GET /items/manufacturers (paged)
  Future<http.Response> getManufacturers({required int limit, required int offset}) {
    return _get('getManufacturers', '/items/manufacturers', {
      'limit': '$limit',
      'offset': '$offset',
    });
  }

  /// GET /items/field-options → data.item_category [pharma, fmcg, …]
  Future<http.Response> getItemFieldOptions() {
    return _get('getItemFieldOptions', '/items/field-options', const {});
  }

  /// GET /inventory/batches/expiring – batches at this store expiring within N days.
  Future<http.Response> getExpiringBatches({
    required String warehouseId,
    required int withinDays,
  }) {
    return _get('getExpiringBatches', '/inventory/batches/expiring', {
      'warehouse_id': warehouseId,
      'within_days': '$withinDays',
    });
  }

  ///****************************************************
  /// Vendors / warehouses / tax

  /// GET /vendors?warehouse_id – the parties that supply this store (Store Mapping).
  Future<http.Response> getVendors({required String warehouseId}) {
    return _get('getVendors', '/vendors', {'warehouse_id': warehouseId});
  }

  /// GET /parties/:id/commercial-profile – the vendor's GST registration type.
  Future<http.Response> getCommercialProfile({required String partyId}) {
    return _get('getCommercialProfile', '/parties/$partyId/commercial-profile', const {});
  }

  /// GET /gstin/:number → data { TradeName, LegalName, … } – the GSTIN's registered name.
  Future<http.Response> getGstin({required String gstin}) {
    return _get('getGstin', '/gstin/${Uri.encodeComponent(gstin)}', const {});
  }

  /// GET /warehouse?limit&offset – used to find the warehouse a vendor owns.
  Future<http.Response> getWarehouses({required int limit, required int offset}) {
    return _get('getWarehouses', '/warehouse', {
      'limit': '$limit',
      'offset': '$offset',
    });
  }

  /// GET /warehouse/:id
  Future<http.Response> getWarehouse({required String warehouseId}) {
    return _get('getWarehouse', '/warehouse/$warehouseId', const {});
  }

  /// GET /items/taxations – an item's taxation_id gives its GST %.
  Future<http.Response> getTaxations() {
    return _get('getTaxations', '/items/taxations', {'limit': '100'});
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
