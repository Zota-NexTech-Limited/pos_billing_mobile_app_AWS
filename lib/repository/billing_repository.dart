import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/billing_dao.dart';
import 'package:pos_billing/dao/party_dao.dart';
import 'package:pos_billing/dao/return_bill_dao.dart';
import 'package:pos_billing/helper/app_session.dart';
import 'package:pos_billing/models/billing/billing_lookup_models.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/models/return_bill/credit_note_model.dart';

/// Thrown with a message that is safe to show the cashier.
class ApiException implements Exception {
  final String message;
  const ApiException(this.message);

  @override
  String toString() => message;
}

/// A page of results plus the server's total (when it sends one).
class PagedResult<T> {
  final List<T> items;
  final int? total;
  const PagedResult(this.items, this.total);
}

/// Composes the Billing / Return Bill APIs and turns raw ids into names.
///
/// The POS APIs only return ids (item, batch, uom group line, location, party) – the web app
/// resolves each with its own lookup, and so does this. Lookups that rarely change (units,
/// locations, UOM groups, parties, items) are cached for the session.
class BillingRepository {
  BillingRepository._();
  static final BillingRepository instance = BillingRepository._();

  final BillingDao _dao = BillingDao();
  final ReturnBillDao _returnDao = ReturnBillDao();
  final PartyDao _partyDao = PartyDao();

  String get _wid => AppSession.warehouseId;

  // caches
  Map<String, String>? _uomNameById;
  Map<String, String>? _locationPathById;
  Map<String, String>? _manufacturerNameById;
  final Map<String, Future<List<UomGroupLineModel>>> _uomGroupLines = {};
  final Map<String, Future<String>> _partyNames = {};
  final Map<String, Future<Map<String, dynamic>?>> _itemRaw = {};
  final Map<String, Future<BatchInfoModel?>> _batches = {};
  final Map<String, String> _invoiceBySaleId = {};
  Future<String?>? _defaultPriceList;
  List<PartyListModel>? _customers;

  /// Forget everything cached for the signed-in user / warehouse. Called on logout, on
  /// session expiry and when a different user or warehouse becomes active, so one login
  /// never sees another's customers, price list or invoice numbers.
  void clearCaches() {
    _uomNameById = null;
    _locationPathById = null;
    _manufacturerNameById = null;
    _uomGroupLines.clear();
    _partyNames.clear();
    _itemRaw.clear();
    _batches.clear();
    _invoiceBySaleId.clear();
    _defaultPriceList = null;
    _customers = null;
  }

  ///****************************************************
  /// Response helpers

  static dynamic decode(http.Response r) {
    try {
      return jsonDecode(r.body);
    } catch (_) {
      return null;
    }
  }

  static bool ok(http.Response r) => r.statusCode >= 200 && r.statusCode < 300;

  static final RegExp _uuid = RegExp(
    r'(\bid[:\s]*)?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}',
    caseSensitive: false,
  );

  /// "details" (validation) → "message" → "error"; ids stripped out.
  static String messageOf(dynamic json, String fallback) {
    String? msg;
    if (json is Map) {
      final details = json['details'];
      if (details is List && details.isNotEmpty) {
        msg = details
            .map(
              (d) => d is Map ? (d['message'] ?? d.toString()) : d.toString(),
            )
            .join('; ');
      } else {
        final m = json['message'] ?? json['error'];
        if (m is String && m.isNotEmpty) msg = m;
        if (m is Map && m['message'] != null) msg = m['message'].toString();
      }
    }
    if (msg == null || msg.trim().isEmpty) return fallback;
    return msg.replaceAll(_uuid, '').replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  }

  static List<Map<String, dynamic>> listOf(dynamic v) {
    if (v is! List) return [];
    return v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  /// The `data` field of a response (null when missing or not JSON).
  static dynamic _dataOf(http.Response r) {
    final json = decode(r);
    return json is Map ? json['data'] : null;
  }

  static Map<String, dynamic>? mapOf(dynamic v) =>
      v is Map ? Map<String, dynamic>.from(v) : null;

  /// `data` when the API wraps, otherwise the body itself.
  static Map<String, dynamic>? dataMap(dynamic json) {
    if (json is! Map) return null;
    return mapOf(json['data']) ?? Map<String, dynamic>.from(json);
  }

  ///****************************************************
  /// Sales

  Future<PagedResult<PosSaleModel>> fetchSales({
    required int limit,
    required int offset,
    Map<String, String> filters = const {},
  }) async {
    final r = await _dao.getSales(
      warehouseId: _wid,
      limit: limit,
      offset: offset,
      filters: filters,
    );
    final json = decode(r);
    if (!ok(r))
      throw ApiException(
        messageOf(json, "Couldn't load bills (${r.statusCode})"),
      );
    final sales = listOf(
      json is Map ? json['data'] : null,
    ).map(PosSaleModel.fromJson).toList();
    for (final s in sales) {
      _invoiceBySaleId[s.id] = s.invoiceNumber;
    }
    final names = await partyNames(sales.map((s) => s.customerPartyId));
    for (final s in sales) {
      s.customerName = names[s.customerPartyId] ?? '';
    }
    final total = json is Map && json['total'] is num
        ? (json['total'] as num).toInt()
        : null;
    return PagedResult(sales, total);
  }

  Future<SaleDetailModel> loadSaleDetail(String saleId) async {
    final r = await _dao.getSaleById(saleId: saleId, warehouseId: _wid);
    final json = decode(r);
    final data = json is Map ? mapOf(json['data']) : null;
    final saleJson = data == null ? null : mapOf(data['sale']);
    if (!ok(r) || saleJson == null)
      throw ApiException(
        messageOf(json, "Couldn't load the bill (${r.statusCode})"),
      );

    final sale = PosSaleModel.fromJson(saleJson);
    final lines = listOf(
      data!['lines'],
    ).map(PosSaleLineModel.fromJson).toList();
    final payments = listOf(
      data['payments'],
    ).map(SalePaymentModel.fromJson).toList();
    _invoiceBySaleId[sale.id] = sale.invoiceNumber;

    await Future.wait([
      resolveLines(lines),
      partyNames([
        sale.customerPartyId,
      ]).then((m) => sale.customerName = m[sale.customerPartyId] ?? ''),
    ]);
    return SaleDetailModel(sale: sale, lines: lines, payments: payments);
  }

  /// Fills item / batch / unit / location names on sale or credit-note lines.
  Future<void> resolveLines(List<PosSaleLineModel> lines) async {
    if (lines.isEmpty) return;
    final itemIds = lines
        .map((l) => l.itemId)
        .where((id) => id.isNotEmpty)
        .toSet();
    final batchIds = lines
        .map((l) => l.batchId)
        .where((id) => id.isNotEmpty)
        .toSet();

    final itemList = await Future.wait(itemIds.map(item));
    final items = {
      for (final i in itemList.whereType<ItemSearchModel>()) i.id: i,
    };
    final batchList = await Future.wait(
      batchIds.map((id) async => MapEntry(id, await batchInfo(id))),
    );
    final batches = {for (final e in batchList) e.key: e.value};
    final groupIds = items.values
        .map((i) => i.uomGroupId)
        .where((g) => g.isNotEmpty)
        .toSet();

    final results = await Future.wait([
      uomNames(),
      locationPaths(),
      Future.wait(groupIds.map(uomGroupLines)),
    ]);
    final uomNameById = results[0] as Map<String, String>;
    final locPathById = results[1] as Map<String, String>;
    final groupLines = (results[2] as List<List<UomGroupLineModel>>).expand(
      (e) => e,
    );
    final uomIdByGroupLine = {for (final g in groupLines) g.id: g.uomId};

    for (final l in lines) {
      final it = items[l.itemId];
      if (it != null) {
        l.itemCode = it.itemCode;
        l.itemName = it.itemName;
        l.genericName = it.genericName;
        l.uomGroupId = it.uomGroupId;
      }
      final b = batches[l.batchId];
      if (b != null) {
        l.batchNumber = b.batchNumber;
        l.expiryDate = b.expiryDate;
        l.mrp = b.mrp;
      }
      final uomId = uomIdByGroupLine[l.uomGroupLineId] ?? '';
      l.uomName = uomNameById[uomId] ?? '';
      l.locationPath = locPathById[l.locationId] ?? '';
    }
  }

  Future<String?> defaultPriceListId() {
    return _defaultPriceList ??= () async {
      try {
        final r = await _dao.getPriceLists();
        if (!ok(r)) return null;
        final lists = listOf(_dataOf(r));
        final def = lists.where((p) => p['is_default'] == true).toList();
        return def.isEmpty ? null : def.first['id']?.toString();
      } catch (_) {
        return null;
      }
    }();
  }

  ///****************************************************
  /// Items / stock

  /// One server search – by name OR by code, never both – one page at a time.
  /// The list comes back exactly in the server's order; nothing is filtered on the phone.
  Future<List<ItemSearchModel>> searchItemsPage({
    required ItemSearchField field,
    required String term,
    required int limit,
    required int offset,
  }) async {
    final q = term.trim();
    // nothing typed → browse every item, paged; otherwise search by the chosen field
    final r = q.isEmpty
        ? await _dao.getItems(limit: limit, offset: offset)
        : await _dao.searchItems(
            field: field.apiKey,
            term: q,
            limit: limit,
            offset: offset,
          );
    if (!ok(r)) {
      throw ApiException(
        messageOf(
          decode(r),
          q.isEmpty ? "Couldn't load items" : "Couldn't search items",
        ),
      );
    }
    return listOf(_dataOf(r))
        .map(ItemSearchModel.fromJson)
        .where((i) => i.id.isNotEmpty)
        .toList();
  }

  /// Name OR code search, best match first (exact / leading code hits outrank name hits).
  /// Used by the alternatives sheet; the item picker uses [searchItemsPage].
  Future<List<ItemSearchModel>> searchItems(String term) async {
    final q = term.trim();
    if (q.isEmpty) return [];
    final responses = await Future.wait([
      _dao
          .searchItems(field: 'name', term: q)
          .catchError((_) => http.Response('{}', 500)),
      _dao
          .searchItems(field: 'code', term: q)
          .catchError((_) => http.Response('{}', 500)),
    ]);
    final merged = <String, ItemSearchModel>{};
    for (final r in responses) {
      if (!ok(r)) continue;
      for (final m in listOf(_dataOf(r))) {
        final it = ItemSearchModel.fromJson(m);
        if (it.id.isNotEmpty) merged.putIfAbsent(it.id, () => it);
      }
    }
    final lower = q.toLowerCase();
    int score(ItemSearchModel i) {
      final code = i.itemCode.toLowerCase();
      final name = i.itemName.toLowerCase();
      if (code == lower) return 100;
      if (name == lower) return 90;
      if (code.startsWith(lower)) return 80;
      if (name.startsWith(lower)) return 70;
      if (name.split(RegExp(r'\s+')).any((w) => w.startsWith(lower))) return 60;
      if (name.contains(lower) || code.contains(lower)) return 50;
      if (i.genericName.toLowerCase().contains(lower)) return 40;
      return 10;
    }

    final list = merged.values.toList()
      ..sort((a, b) => score(b).compareTo(score(a)));
    return list.take(30).toList();
  }

  /// Barcode → item (labels printed with the item code scan as that code).
  Future<ItemSearchModel?> itemByBarcode(String code) async {
    try {
      final r = await _dao.getItemByBarcode(code: code);
      if (ok(r)) {
        final m = dataMap(decode(r));
        if (m != null && m['id'] != null) return ItemSearchModel.fromJson(m);
      }
    } catch (_) {}
    List<ItemSearchModel> hits;
    try {
      hits = await searchItemsPage(
        field: ItemSearchField.code,
        term: code,
        limit: 20,
        offset: 0,
      );
    } catch (_) {
      return null;
    }
    final exact = hits.where(
      (i) => i.itemCode.toLowerCase() == code.toLowerCase(),
    );
    return exact.isEmpty ? null : exact.first;
  }

  /// The full item master record (GET /items/:id), cached.
  Future<Map<String, dynamic>?> itemRaw(String itemId) {
    final pending = _itemRaw[itemId] ??= () async {
      try {
        final r = await _dao.getItem(itemId: itemId);
        final m = dataMap(decode(r));
        if (!ok(r) || m == null) return null;
        return {...m, 'id': m['id'] ?? itemId};
      } catch (_) {
        return null;
      }
    }();
    return pending.then((m) {
      if (m == null) _itemRaw.remove(itemId); // retry next time
      return m;
    });
  }

  Future<ItemSearchModel?> item(String itemId) async {
    final m = await itemRaw(itemId);
    return m == null ? null : ItemSearchModel.fromJson(m);
  }

  /// Items sharing a molecule with [itemId], each with its live stock.
  Future<List<AlternativeItemModel>> alternatives(String itemId) async {
    final r = await _dao.getItemAlternatives(itemId: itemId);
    if (!ok(r))
      throw ApiException(
        messageOf(decode(r), 'Failed to load alternatives for this item'),
      );
    final items = listOf(
      _dataOf(r),
    ).map(ItemSearchModel.fromJson).where((i) => i.id.isNotEmpty).toList();
    final stock = await Future.wait(items.map((i) => availableQty(i.id)));
    return [
      for (int i = 0; i < items.length; i++)
        AlternativeItemModel(item: items[i], availQty: stock[i]),
    ];
  }

  Future<List<CompositionModel>> compositions(String itemId) async {
    try {
      final r = await _dao.getItemCompositions(itemId: itemId);
      if (!ok(r)) return [];
      return listOf(_dataOf(r)).map(CompositionModel.fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<BatchOptionModel>> itemBatches(String itemId) async {
    try {
      final r = await _dao.getItemBatches(itemId: itemId, warehouseId: _wid);
      if (!ok(r)) return [];
      final list = listOf(_dataOf(r)).map(BatchOptionModel.fromJson).toList();
      list.sort((a, b) {
        if (a.expiryDate == null) return 1;
        if (b.expiryDate == null) return -1;
        return a.expiryDate!.compareTo(b.expiryDate!);
      });
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<List<StockQuantModel>> quants(String itemId) async {
    final r = await _dao.getQuants(itemId: itemId, warehouseId: _wid);
    if (!ok(r))
      throw ApiException(messageOf(decode(r), "Couldn't check stock"));
    return listOf(_dataOf(r)).map(StockQuantModel.fromJson).toList();
  }

  /// Total available (quantity − reserved) across every batch; null when the lookup fails.
  Future<double?> availableQty(String itemId) async {
    try {
      final q = await quants(itemId);
      return q.fold<double>(0, (s, e) => s + e.available);
    } catch (_) {
      return null;
    }
  }

  /// Where a manually picked batch sits – the location that actually has stock of it.
  Future<StockQuantModel?> batchLocation(String itemId, String batchId) async {
    try {
      final forBatch = (await quants(
        itemId,
      )).where((q) => q.batchId == batchId).toList();
      if (forBatch.isEmpty) return null;
      final withStock = forBatch.where((q) => q.available > 0);
      return withStock.isNotEmpty ? withStock.first : forBatch.first;
    } catch (_) {
      return null;
    }
  }

  Future<List<BatchAllocationModel>> batchSelection({
    required String itemId,
    required double quantity,
    required String uomId,
  }) async {
    final r = await _dao.batchSelection(
      warehouseId: _wid,
      itemId: itemId,
      quantity: quantity,
      uomId: uomId,
    );
    final json = decode(r);
    if (!ok(r))
      throw ApiException(messageOf(json, "Couldn't auto-pick a batch"));
    final data = json is Map ? mapOf(json['data']) : null;
    final items = listOf(data?['items']);
    if (items.isEmpty) return [];
    return listOf(
      items.first['allocations'],
    ).map(BatchAllocationModel.fromJson).toList();
  }

  Future<BatchInfoModel?> batchInfo(String batchId) {
    return _batches[batchId] ??= () async {
      try {
        final r = await _dao.getBatch(batchId: batchId, warehouseId: _wid);
        final m = dataMap(decode(r));
        if (!ok(r) || m == null) return null;
        return BatchInfoModel(
          batchNumber: m['batch_number']?.toString() ?? '',
          expiryDate: DateTime.tryParse(m['expiry_date']?.toString() ?? ''),
          mrp: double.tryParse(m['mrp']?.toString() ?? '') ?? 0.0,
        );
      } catch (_) {
        return null;
      }
    }();
  }

  Future<List<UomGroupLineModel>> uomGroupLines(String groupId) {
    final pending = _uomGroupLines[groupId] ??= () async {
      final r = await _dao.getUomGroup(groupId: groupId);
      final data = _dataOf(r);
      if (!ok(r)) throw const ApiException('Unit lookup failed');
      return listOf(data is Map ? data['lines'] : null)
          .map(
            (l) => UomGroupLineModel(
              id: l['id']?.toString() ?? '',
              uomId: l['uom_id']?.toString() ?? '',
            ),
          )
          .toList();
    }();
    // a failed lookup is retried next time
    return pending.catchError((Object e) {
      _uomGroupLines.remove(groupId);
      return <UomGroupLineModel>[];
    });
  }

  Future<Map<String, String>> uomNames() async {
    if (_uomNameById != null) return _uomNameById!;
    try {
      final r = await _dao.getUoms();
      if (!ok(r)) return {};
      _uomNameById = {
        for (final u in listOf(_dataOf(r)))
          u['id']?.toString() ?? '': u['name']?.toString() ?? '',
      };
      return _uomNameById!;
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, String>> locationPaths() async {
    if (_locationPathById != null) return _locationPathById!;
    try {
      final r = await _dao.getLocations(warehouseId: _wid);
      if (!ok(r)) return {};
      _locationPathById = {
        for (final l in listOf(_dataOf(r)))
          l['id']?.toString() ?? '': l['path']?.toString() ?? '',
      };
      return _locationPathById!;
    } catch (_) {
      return {};
    }
  }

  Future<String> manufacturerName(String id) async {
    if (id.isEmpty) return '';
    if (_manufacturerNameById == null) {
      try {
        final r = await _dao.getManufacturers();
        if (ok(r)) {
          _manufacturerNameById = {
            for (final m in listOf(_dataOf(r)))
              m['id']?.toString() ?? '': m['name']?.toString() ?? '',
          };
        }
      } catch (_) {}
    }
    return _manufacturerNameById?[id] ?? '';
  }

  ///****************************************************
  /// Parties / doctors

  static String partyDisplayName(Map<String, dynamic> p) {
    final company = p['company_name']?.toString() ?? '';
    if (company.isNotEmpty) return company;
    final name = '${p['first_name'] ?? ''} ${p['last_name'] ?? ''}'.trim();
    if (name.isNotEmpty) return name;
    return p['phone_primary']?.toString() ?? p['party_code']?.toString() ?? '';
  }

  /// One GET /parties/:id per id not already cached.
  Future<Map<String, String>> partyNames(Iterable<String> ids) async {
    final unique = ids.where((id) => id.isNotEmpty).toSet();
    final entries = await Future.wait(
      unique.map((id) async {
        final name = await (_partyNames[id] ??= () async {
          try {
            final r = await _dao.getParty(partyId: id);
            final m = dataMap(decode(r));
            return ok(r) && m != null ? partyDisplayName(m) : '';
          } catch (_) {
            return '';
          }
        }());
        if (name.isEmpty) _partyNames.remove(id);
        return MapEntry(id, name);
      }),
    );
    return Map.fromEntries(entries);
  }

  void rememberParty(PartyListModel p) {
    if (p.id == null) return;
    _partyNames[p.id!] = Future.value(p.displayName);
    _customers?.insert(0, p);
  }

  /// Every active customer (GET /parties has no search param – the web app does the same).
  Future<List<PartyListModel>> allCustomers({bool refresh = false}) async {
    if (_customers != null && !refresh) return _customers!;
    const limit = 100;
    final all = <PartyListModel>[];
    for (int offset = 0; offset < 5000; offset += limit) {
      final r = await _partyDao.getPartyList(limit: limit, offset: offset);
      final json = decode(r);
      if (r.statusCode != 200)
        throw ApiException(messageOf(json, "Couldn't load customers"));
      final page = listOf(
        json is Map ? json['data'] : null,
      ).map(PartyListModel.fromJson).toList();
      all.addAll(page);
      if (page.length < limit) break;
    }
    _customers = all.where((p) => p.isActive != false).toList();
    for (final p in _customers!) {
      if (p.id != null) _partyNames[p.id!] = Future.value(p.displayName);
    }
    return _customers!;
  }

  /// Billing addresses first, then shipping; default first within each.
  Future<List<PartyAddressModel>> partyAddresses(String partyId) async {
    final r = await _dao.getPartyAddresses(partyId: partyId);
    if (!ok(r))
      throw ApiException(
        messageOf(decode(r), 'Failed to load customer addresses'),
      );
    final list = listOf(_dataOf(r)).map(PartyAddressModel.fromJson).toList();
    list.sort((a, b) {
      if (a.isBilling != b.isBilling) return a.isBilling ? -1 : 1;
      if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
      return 0;
    });
    return list;
  }

  Future<void> createPartyAddress(
    String partyId,
    Map<String, dynamic> body,
  ) async {
    final r = await _dao.createPartyAddress(partyId: partyId, body: body);
    if (!ok(r))
      throw ApiException(messageOf(decode(r), 'Failed to add address'));
  }

  Future<void> setDefaultAddress(String partyId, PartyAddressModel a) async {
    final r = await _dao.updatePartyAddress(
      partyId: partyId,
      addressId: a.id,
      body: {'address_type': a.addressType, 'is_default': true},
    );
    if (!ok(r))
      throw ApiException(messageOf(decode(r), 'Failed to set default address'));
  }

  Future<List<DoctorModel>> searchDoctors(String name) async {
    final r = await _dao.searchDoctors(warehouseId: _wid, name: name);
    if (!ok(r)) return [];
    return listOf(_dataOf(r)).map(DoctorModel.fromJson).toList();
  }

  Future<DoctorModel> createDoctor({
    required String name,
    String? phone,
  }) async {
    final r = await _dao.createDoctor(
      body: {
        'warehouse_id': _wid,
        'name': name,
        'phone': (phone == null || phone.isEmpty) ? null : phone,
        'created_by': AppSession.userId,
      },
    );
    final json = decode(r);
    final m = dataMap(json);
    if (!ok(r) || m == null || m['id'] == null)
      throw ApiException(messageOf(json, 'Failed to add doctor'));
    return DoctorModel.fromJson(m);
  }

  ///****************************************************
  /// Credit notes (Return Bill)

  Future<PagedResult<CreditNoteModel>> fetchCreditNotes({
    required int limit,
    required int offset,
  }) async {
    final r = await _returnDao.getCreditNotes(
      warehouseId: _wid,
      limit: limit,
      offset: offset,
    );
    final json = decode(r);
    if (!ok(r))
      throw ApiException(
        messageOf(json, "Couldn't load return bills (${r.statusCode})"),
      );
    final notes = listOf(
      json is Map ? json['data'] : null,
    ).map(CreditNoteModel.fromJson).toList();

    final invoices = await invoiceNumbers(notes.map((n) => n.posSaleId));
    final names = await partyNames(notes.map((n) => n.customerPartyId));
    for (final n in notes) {
      n.billInvoice = invoices[n.posSaleId] ?? '';
      n.customerName = names[n.customerPartyId] ?? '';
    }
    final total = json is Map && json['total'] is num
        ? (json['total'] as num).toInt()
        : null;
    return PagedResult(notes, total);
  }

  /// Bill invoice numbers for credit notes – from bills already seen, else GET /pos/sales/:id.
  Future<Map<String, String>> invoiceNumbers(Iterable<String> saleIds) async {
    final missing = saleIds
        .where((id) => id.isNotEmpty && !_invoiceBySaleId.containsKey(id))
        .toSet();
    await Future.wait(
      missing.map((id) async {
        try {
          final r = await _dao.getSaleById(saleId: id, warehouseId: _wid);
          final data = _dataOf(r);
          final sale = data is Map ? data['sale'] : null;
          if (ok(r) && sale is Map)
            _invoiceBySaleId[id] = sale['invoice_number']?.toString() ?? '';
        } catch (_) {}
      }),
    );
    return {for (final id in saleIds) id: _invoiceBySaleId[id] ?? ''};
  }

  Future<CreditNoteDetailModel> loadCreditNoteDetail(String id) async {
    final r = await _returnDao.getCreditNoteById(id: id, warehouseId: _wid);
    final json = decode(r);
    final data = json is Map ? mapOf(json['data']) : null;
    final cnJson = data == null ? null : mapOf(data['creditNote']);
    if (!ok(r) || cnJson == null)
      throw ApiException(
        messageOf(json, "Couldn't load the return bill (${r.statusCode})"),
      );

    final note = CreditNoteModel.fromJson(cnJson);
    final lines = listOf(
      data!['lines'],
    ).map(PosSaleLineModel.fromJson).toList();
    final refunds = listOf(
      data['refunds'],
    ).map(SalePaymentModel.fromJson).toList();
    await Future.wait([
      resolveLines(lines),
      partyNames([
        note.customerPartyId,
      ]).then((m) => note.customerName = m[note.customerPartyId] ?? ''),
      invoiceNumbers([
        note.posSaleId,
      ]).then((m) => note.billInvoice = m[note.posSaleId] ?? ''),
    ]);
    return CreditNoteDetailModel(note: note, lines: lines, refunds: refunds);
  }

  /// True when a live (not voided) return already exists for the bill – only one is allowed.
  Future<bool> hasActiveReturn(String saleId) async {
    final r = await _returnDao.getCreditNotes(
      warehouseId: _wid,
      posSaleId: saleId,
    );
    if (!ok(r))
      throw ApiException(
        messageOf(decode(r), "Couldn't check existing returns"),
      );
    final notes = listOf(_dataOf(r)).map(CreditNoteModel.fromJson);
    return notes.any((n) => !n.isVoided);
  }
}

/// What the billing item search box searches by – sent as ?name= or ?code=.
enum ItemSearchField {
  name('Name', 'name'),
  code('Code', 'code');

  final String label;
  final String apiKey;
  const ItemSearchField(this.label, this.apiKey);
}
