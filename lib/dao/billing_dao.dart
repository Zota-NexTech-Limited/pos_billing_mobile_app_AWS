import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/api_client.dart';

/// Every API the Billing screens call – same endpoints the zota web Billing page uses.
class BillingDao {
  ///****************************************************
  /// Sales (bills)

  /// GET /pos/sales – newest first, paged.
  Future<http.Response> getSales({
    required String warehouseId,
    required int limit,
    required int offset,
    Map<String, String> filters = const {},
  }) {
    final query = {
      'warehouse_id': warehouseId,
      'limit': '$limit',
      'offset': '$offset',
      ...filters,
    };
    return _get('getSales', '/pos/sales', query);
  }

  /// GET /pos/sales/:id → { sale, lines, schemes, payments }
  Future<http.Response> getSaleById({
    required String saleId,
    required String warehouseId,
  }) {
    return _get('getSaleById', '/pos/sales/$saleId', {
      'warehouse_id': warehouseId,
    });
  }

  /// POST /pos/sales/draft – mints the invoice number for a new bill.
  Future<http.Response> createDraft({required Map<String, dynamic> body}) {
    return _post('createDraft', '/pos/sales/draft', body);
  }

  /// PATCH /pos/sales/:id – saves the draft basket; the server prices every line.
  Future<http.Response> updateDraft({
    required String saleId,
    required Map<String, dynamic> body,
  }) {
    return _patch('updateDraft', '/pos/sales/$saleId', body);
  }

  /// POST /pos/sales/:id/save – finalises the bill with its payments.
  Future<http.Response> saveSale({
    required String saleId,
    required Map<String, dynamic> body,
  }) {
    return _post('saveSale', '/pos/sales/$saleId/save', body);
  }

  /// GET /pricing/price-lists – used to find the org default list.
  Future<http.Response> getPriceLists() {
    return _get('getPriceLists', '/pricing/price-lists', {'limit': '100'});
  }

  ///****************************************************
  /// Items / stock

  /// GET /items/search?name=…&limit&offset  or  ?code=…&limit&offset
  Future<http.Response> searchItems({
    required String field,
    required String term,
    int limit = 30,
    int offset = 0,
  }) {
    return _get('searchItems', '/items/search', {
      field: term,
      'limit': '$limit',
      'offset': '$offset',
    });
  }

  /// GET /items?limit&offset – the full item list, paged (item picker with nothing typed).
  Future<http.Response> getItems({int limit = 20, int offset = 0}) {
    return _get('getItems', '/items', {
      'limit': '$limit',
      'offset': '$offset',
    });
  }

  /// GET /items/barcode/:code
  Future<http.Response> getItemByBarcode({required String code}) {
    return _get(
      'getItemByBarcode',
      '/items/barcode/${Uri.encodeComponent(code)}',
      const {},
    );
  }

  /// GET /items/:id
  Future<http.Response> getItem({required String itemId}) {
    return _get('getItem', '/items/$itemId', const {});
  }

  /// GET /items/:id/alternatives – active items sharing a molecule, most-shared first.
  Future<http.Response> getItemAlternatives({required String itemId}) {
    return _get('getItemAlternatives', '/items/$itemId/alternatives', const {});
  }

  /// GET /items/:id/compositions – molecules with strength / unit.
  Future<http.Response> getItemCompositions({required String itemId}) {
    return _get('getItemCompositions', '/items/$itemId/compositions', const {});
  }

  /// GET /items/uoms
  Future<http.Response> getUoms() {
    return _get('getUoms', '/items/uoms', const {});
  }

  /// GET /items/uom-groups/:id → data.lines [{ id, uom_id }]
  Future<http.Response> getUomGroup({required String groupId}) {
    return _get('getUomGroup', '/items/uom-groups/$groupId', {
      'group_id': groupId,
    });
  }

  /// GET /items/manufacturers
  Future<http.Response> getManufacturers() {
    return _get('getManufacturers', '/items/manufacturers', {'limit': '100'});
  }

  /// GET /inventory/transfers/items/:id/batches – batches of the item that have stock.
  Future<http.Response> getItemBatches({
    required String itemId,
    required String warehouseId,
  }) {
    return _get(
      'getItemBatches',
      '/inventory/transfers/items/$itemId/batches',
      {'warehouse_id': warehouseId},
    );
  }

  /// GET /inventory/batches/:id
  Future<http.Response> getBatch({
    required String batchId,
    required String warehouseId,
  }) {
    return _get('getBatch', '/inventory/batches/$batchId', {
      'warehouse_id': warehouseId,
    });
  }

  /// GET /inventory/quants?item_id – stock per batch per location.
  Future<http.Response> getQuants({
    required String itemId,
    required String warehouseId,
  }) {
    return _get('getQuants', '/inventory/quants', {
      'warehouse_id': warehouseId,
      'item_id': itemId,
    });
  }

  /// POST /inventory/batch-selection – the warehouse's auto pick (FEFO) for a quantity.
  Future<http.Response> batchSelection({
    required String warehouseId,
    required String itemId,
    required double quantity,
    required String uomId,
  }) {
    return _post(
      'batchSelection',
      '/inventory/batch-selection',
      {
        'items': [
          {'item_id': itemId, 'quantity': quantity, 'uom_id': uomId},
        ],
      },
      query: {'warehouse_id': warehouseId},
    );
  }

  /// GET /inventory/locations
  Future<http.Response> getLocations({required String warehouseId}) {
    return _get('getLocations', '/inventory/locations', {
      'warehouse_id': warehouseId,
      'limit': '100',
    });
  }

  ///****************************************************
  /// Parties / doctors

  /// GET /parties/:id
  Future<http.Response> getParty({required String partyId}) {
    return _get('getParty', '/parties/$partyId', const {});
  }

  /// GET /parties/:id/addresses
  Future<http.Response> getPartyAddresses({required String partyId}) {
    return _get('getPartyAddresses', '/parties/$partyId/addresses', const {});
  }

  /// POST /parties/:id/addresses
  Future<http.Response> createPartyAddress({
    required String partyId,
    required Map<String, dynamic> body,
  }) {
    return _post('createPartyAddress', '/parties/$partyId/addresses', body);
  }

  /// PATCH /parties/:id/addresses/:addressId (used to set the default address)
  Future<http.Response> updatePartyAddress({
    required String partyId,
    required String addressId,
    required Map<String, dynamic> body,
  }) {
    return _patch(
      'updatePartyAddress',
      '/parties/$partyId/addresses/$addressId',
      body,
    );
  }

  /// GET /doctors/search?name=
  Future<http.Response> searchDoctors({
    required String warehouseId,
    required String name,
  }) {
    return _get('searchDoctors', '/doctors/search', {
      'warehouse_id': warehouseId,
      'name': name,
      'limit': '20',
    });
  }

  /// POST /doctors
  Future<http.Response> createDoctor({required Map<String, dynamic> body}) {
    return _post('createDoctor', '/doctors', body);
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

  Future<http.Response> _patch(
    String name,
    String path,
    Map<String, dynamic> body,
  ) => ApiClient.patch(name, ApiClient.uri(path), body);
}
