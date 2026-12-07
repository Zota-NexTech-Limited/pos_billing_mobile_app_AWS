import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:pos_billing/dao/billing_dao.dart';
import 'package:pos_billing/dao/purchase_order_dao.dart';
import 'package:pos_billing/helper/app_session.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/models/billing/billing_lookup_models.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';

/// A replenishment rule (min-max level) for one item at this store.
class _Rule {
  final String defaultVendorId;
  final String sourceWarehouseId;
  final double minDays;
  final double maxDays;
  const _Rule(this.defaultVendorId, this.sourceWarehouseId, this.minDays, this.maxDays);
}

/// Below-min items plus how many were left out because a hub (not a vendor) supplies them.
class BelowMinResult {
  final List<PoCatalogItem> items;
  final int hubItemCount;
  const BelowMinResult(this.items, this.hubItemCount);
}

/// Composes the Purchase Order APIs: min-max shortfalls, item tiles (stock / min / max in the
/// purchasing unit), vendors with their supplier warehouse and addresses, and placing the PO.
///
/// Item records, unit names and party names come from [BillingRepository]'s session caches.
class PurchaseOrderRepository {
  PurchaseOrderRepository._();
  static final PurchaseOrderRepository instance = PurchaseOrderRepository._();

  /// Demand window the min / max quantities are worked out over (same default as web).
  static const int demandDays = 30;

  final PurchaseOrderDao _dao = PurchaseOrderDao();
  final BillingDao _billingDao = BillingDao();
  BillingRepository get _billing => BillingRepository.instance;

  String get _wid => AppSession.warehouseId;

  // caches
  Map<String, _Rule>? _rules;
  Map<String, double>? _avgSales;
  Map<String, double>? _taxPctById;
  List<PoVendor>? _vendors;
  Future<List<Map<String, dynamic>>>? _allWarehouses;
  String? _buyerOwnerPartyId;
  final Map<String, Future<List<PoUomOption>>> _uomOptions = {};

  void clearCaches() {
    _rules = null;
    _avgSales = null;
    _taxPctById = null;
    _vendors = null;
    _allWarehouses = null;
    _buyerOwnerPartyId = null;
    _uomOptions.clear();
    _idLists.clear();
    _manufacturers = null;
    _categories = null;
  }

  static final DateFormat _apiDate = DateFormat('yyyy-MM-dd');

  ///****************************************************
  /// Purchase order list / detail

  /// Every PO of this store (the API pages at 100), newest first, vendor names resolved.
  Future<List<PurchaseOrderModel>> fetchOrders() async {
    const limit = 100;
    final all = <PurchaseOrderModel>[];
    for (int offset = 0; offset < 10000; offset += limit) {
      final r = await _dao.getOrders(warehouseId: _wid, limit: limit, offset: offset);
      if (!BillingRepository.ok(r)) {
        throw ApiException(
          BillingRepository.messageOf(
            BillingRepository.decode(r),
            "Couldn't load purchase orders",
          ),
        );
      }
      final json = BillingRepository.decode(r);
      final page = BillingRepository.listOf(json is Map ? json['data'] : null)
          .map(PurchaseOrderModel.fromJson)
          .toList();
      all.addAll(page);
      if (page.length < limit) break;
    }
    all.sort((a, b) {
      final ad = a.created ?? a.orderDate ?? DateTime(2000);
      final bd = b.created ?? b.orderDate ?? DateTime(2000);
      return bd.compareTo(ad);
    });
    final names = await _billing.partyNames(all.map((o) => o.vendorPartyId));
    for (final o in all) {
      o.vendorName = names[o.vendorPartyId] ?? '';
    }
    return all;
  }

  Future<PurchaseOrderDetailModel> loadOrderDetail(String poId) async {
    final r = await _dao.getOrderDocuments(poId: poId, warehouseId: _wid);
    final json = BillingRepository.decode(r);
    if (!BillingRepository.ok(r)) {
      throw ApiException(
        BillingRepository.messageOf(json, "Couldn't load the purchase order"),
      );
    }
    final body = BillingRepository.dataMap(json) ?? {};
    final order = PurchaseOrderModel.fromJson(
      BillingRepository.mapOf(body['order']) ??
          BillingRepository.mapOf(body['purchaseOrder']) ??
          body,
    );
    final lines = BillingRepository.listOf(body['lines'])
        .map(PurchaseOrderLineModel.fromJson)
        .toList();

    final names = await _billing.partyNames([order.vendorPartyId]);
    order.vendorName = names[order.vendorPartyId] ?? '';

    // name every line's item and unit
    await Future.wait(
      lines.map((l) async {
        final raw = await _billing.itemRaw(l.itemId);
        if (raw == null) {
          l.itemName = 'Item not found';
          return;
        }
        final item = ItemSearchModel.fromJson(raw);
        l.itemCode = item.itemCode;
        l.itemName = item.displayName;
        final uoms = await uomOptions(item.uomGroupId);
        final u = uoms.where((u) => u.lineId == l.uomGroupLineId);
        l.uomName = u.isEmpty ? '' : u.first.uomName;
      }),
    );

    return PurchaseOrderDetailModel(
      order: order,
      lines: lines,
      receiptCount: BillingRepository.listOf(body['receipts']).length,
      invoiceCount: BillingRepository.listOf(body['invoices']).length,
    );
  }

  ///****************************************************
  /// Item tiles

  /// Every item below its min level at this store (GET /warehouse/replenishment-shortfalls),
  /// as tiles. Items a hub replenishes (rule has a source warehouse) are a stock transfer, not
  /// a PO, so they are left out and only counted.
  Future<BelowMinResult> loadBelowMin({bool refresh = false}) async {
    if (refresh) {
      _rules = null;
      _avgSales = null;
      _idLists.clear();
    }
    final r = await _dao.getShortfalls(warehouseId: _wid, numDays: demandDays);
    final json = BillingRepository.decode(r);
    if (!BillingRepository.ok(r)) {
      throw ApiException(
        BillingRepository.messageOf(json, "Couldn't load below-min items"),
      );
    }
    final rows = BillingRepository.listOf(json is Map ? json['data'] : null);
    final meta = json is Map ? BillingRepository.mapOf(json['meta']) : null;
    final onOrder = BillingRepository.listOf(meta?['in_flight'])
        .map((f) => f['item_id']?.toString() ?? '')
        .toSet();

    final rules = await _loadRules();
    await _loadTaxations();

    var hubCount = 0;
    final wanted = <Map<String, dynamic>>[];
    for (final row in rows) {
      if ((row['warehouse_id']?.toString() ?? _wid) != _wid) continue;
      final itemId = row['item_id']?.toString() ?? '';
      if (itemId.isEmpty) continue;
      if ((rules[itemId]?.sourceWarehouseId ?? '').isNotEmpty) {
        hubCount++;
        continue;
      }
      wanted.add(row);
    }

    final items = await _inBatches<Map<String, dynamic>, PoCatalogItem?>(
      wanted,
      (row) => _catalogItem(
        row['item_id'].toString(),
        availBase: BillingCalc.toDoubleOrNull(row['current_qty']),
        minBase: BillingCalc.toDoubleOrNull(row['min_qty']),
        maxBase: BillingCalc.toDoubleOrNull(row['max_qty']),
        avgPerDay: BillingCalc.toDoubleOrNull(row['average_sales_per_day']),
        alreadyOnOrder: onOrder.contains(row['item_id'].toString()),
      ),
    );
    final list = items.whereType<PoCatalogItem>().toList()
      ..sort((a, b) => a.item.itemCode.compareTo(b.item.itemCode));
    return BelowMinResult(list, hubCount);
  }

  ///****************************************************
  /// All Items tab – browse (no text) / search (text), paged, with filters

  // Id lists built on the phone for filters the server can't apply (see PoItemFilter).
  final Map<String, Future<List<String>>> _idLists = {};
  List<PoManufacturer>? _manufacturers;
  List<String>? _categories;

  /// One page of item tiles for the All Items tab.
  ///
  ///  * No text, no phone-side filter → GET /items (category / manufacturer on the server)
  ///  * Text (name or code) or molecule → GET /items/search (name|code, molecule_name,
  ///    manufacturer_name; only items this store may buy)
  ///  * Vendor / has min-max / near expiry / fast moving → those have no server filter, so the
  ///    phone builds the list of matching item ids from the min-max levels, the expiring
  ///    batches and the average sales, then pages through it, checking the remaining filters
  ///    (text, category, manufacturer) on each item.
  Future<PoCatalogPage> browseCatalog({
    required String term,
    required ItemSearchField field,
    required PoItemFilter filter,
    required int limit,
    required int offset,
  }) async {
    await Future.wait([_loadRules(), _loadAvgSales(), _loadTaxations()]);
    if (filter.needsIdList) {
      return _browseIdList(term: term, field: field, filter: filter, limit: limit, offset: offset);
    }

    final q = term.trim();
    final List<Map<String, dynamic>> raws;
    if (q.isEmpty && filter.molecule.trim().isEmpty) {
      final r = await _dao.getItems(
        limit: limit,
        offset: offset,
        category: filter.category,
        manufacturerId: filter.manufacturerId,
      );
      raws = _pageOrThrow(r, "Couldn't load items");
    } else {
      final r = await _dao.searchItems(
        warehouseId: _wid,
        limit: limit,
        offset: offset,
        name: field == ItemSearchField.name ? q : '',
        code: field == ItemSearchField.code ? q : '',
        moleculeName: filter.molecule.trim(),
        manufacturerName: filter.manufacturerName,
      );
      raws = _pageOrThrow(r, "Couldn't search items");
    }
    // server paging: a full page means there may be more, whatever the phone filters out
    final kept = raws.where((m) => _matchesLocal(m, filter, term: '', field: field)).toList();
    final tiles = await _inBatches<Map<String, dynamic>, PoCatalogItem?>(
      kept,
      (m) => _catalogItem(m['id']?.toString() ?? '', rawHint: m),
    );
    return PoCatalogPage(
      items: tiles.whereType<PoCatalogItem>().toList(),
      nextOffset: offset + limit,
      hasMore: raws.length >= limit,
    );
  }

  List<Map<String, dynamic>> _pageOrThrow(http.Response r, String fallback) {
    if (!BillingRepository.ok(r)) {
      throw ApiException(BillingRepository.messageOf(BillingRepository.decode(r), fallback));
    }
    final json = BillingRepository.decode(r);
    return BillingRepository.listOf(json is Map ? json['data'] : null)
        .where((m) => (m['id']?.toString() ?? '').isNotEmpty)
        .toList();
  }

  /// Checks done on the phone: active & purchasable, category, manufacturer, min-max level,
  /// vendor (min-max level's default vendor, else the item's own) and, for id lists, the text.
  bool _matchesLocal(
    Map<String, dynamic> m,
    PoItemFilter f, {
    required String term,
    required ItemSearchField field,
  }) {
    if (m['is_active'] == false || m['is_purchase_item'] == false) return false;
    if (m['is_discontinued'] == true) return false;
    final id = m['id']?.toString() ?? '';
    if (f.category.isNotEmpty && m['item_category']?.toString() != f.category) return false;
    if (f.manufacturerId.isNotEmpty &&
        (m['manufacturer_id'] ?? m['manufacturer'])?.toString() != f.manufacturerId) {
      return false;
    }
    final rules = _rules ?? const <String, _Rule>{};
    if (f.minMax == MinMaxFilter.withLevel && !rules.containsKey(id)) return false;
    if (f.minMax == MinMaxFilter.withoutLevel && rules.containsKey(id)) return false;
    if (f.vendorId.isNotEmpty) {
      final ruleVendor = rules[id]?.defaultVendorId ?? '';
      final vendor = ruleVendor.isNotEmpty ? ruleVendor : (m['default_vendor_id']?.toString() ?? '');
      if (vendor != f.vendorId) return false;
    }
    final q = term.trim().toLowerCase();
    if (q.isNotEmpty) {
      final hay = field == ItemSearchField.code
          ? (m['item_code']?.toString() ?? '').toLowerCase()
          : '${m['item_name'] ?? ''} ${m['item_generic_name'] ?? ''}'.toLowerCase();
      if (!hay.contains(q)) return false;
    }
    return true;
  }

  /// Pages through the id list built for [filter]: items are fetched one by one (cached) and
  /// the rest of the filters checked on the phone, until a page is full or ~60 ids were scanned
  /// (so one page never stalls); [PoCatalogPage.nextOffset] carries on from there.
  Future<PoCatalogPage> _browseIdList({
    required String term,
    required ItemSearchField field,
    required PoItemFilter filter,
    required int limit,
    required int offset,
  }) async {
    final ids = await (_idLists[filter.key] ??= _buildIdList(filter).catchError((Object e) {
      _idLists.remove(filter.key);
      throw e;
    }));
    const maxScan = 60;
    final kept = <Map<String, dynamic>>[];
    var i = offset;
    while (i < ids.length && kept.length < limit && i - offset < maxScan) {
      final chunk = ids.sublist(i, math.min(i + 8, ids.length));
      final raws = await Future.wait(chunk.map(_billing.itemRaw));
      for (final m in raws) {
        if (m != null && _matchesLocal(m, filter, term: term, field: field)) kept.add(m);
      }
      i += chunk.length;
    }
    final tiles = await _inBatches<Map<String, dynamic>, PoCatalogItem?>(
      kept,
      (m) => _catalogItem(m['id']?.toString() ?? '', rawHint: m),
    );
    return PoCatalogPage(
      items: tiles.whereType<PoCatalogItem>().toList(),
      nextOffset: i,
      hasMore: i < ids.length,
    );
  }

  /// The ids that satisfy every phone-side filter, in display order (fast movers first when
  /// asked, else soonest-expiring first, else min-max level order).
  Future<List<String>> _buildIdList(PoItemFilter f) async {
    final rules = await _loadRules();
    List<String>? ids; // null = no restriction yet
    void intersect(Iterable<String> next) {
      final set = next.toSet();
      ids = ids == null ? set.toList() : ids!.where(set.contains).toList();
    }

    if (f.vendorId.isNotEmpty) {
      // Only min-max levels can be listed by vendor; an item's own default vendor is checked
      // per item in _matchesLocal (which needs the item to be in the list already).
      intersect(rules.entries.where((e) => e.value.defaultVendorId == f.vendorId).map((e) => e.key));
    }
    if (f.minMax == MinMaxFilter.withLevel) intersect(rules.keys);
    if (f.nearExpiryDays != null) {
      final r = await _dao.getExpiringBatches(warehouseId: _wid, withinDays: f.nearExpiryDays!);
      final batches = _pageOrThrow(r, "Couldn't load expiring batches");
      batches.sort((a, b) => (a['expiry_date']?.toString() ?? '').compareTo(b['expiry_date']?.toString() ?? ''));
      final ordered = <String>[];
      for (final b in batches) {
        final id = b['item_id']?.toString() ?? '';
        if (id.isNotEmpty && !ordered.contains(id)) ordered.add(id);
      }
      intersect(ordered);
    }
    if (f.fastMoving) {
      final avg = _avgSales ?? const <String, double>{};
      if (ids == null) {
        intersect(avg.entries.where((e) => e.value > 0).map((e) => e.key));
      }
      ids!.sort((a, b) => (avg[b] ?? 0).compareTo(avg[a] ?? 0));
    }
    if (f.minMax == MinMaxFilter.withoutLevel) {
      ids = (ids ?? const <String>[]).where((id) => !rules.containsKey(id)).toList();
    }
    return ids ?? const [];
  }

  /// Vendors, manufacturers and categories for the filter sheet (cached).
  Future<PoFilterOptions> filterOptions() async {
    final results = await Future.wait<dynamic>([
      vendors().catchError((Object _) => <PoVendor>[]),
      _loadManufacturers(),
      _loadCategories(),
    ]);
    return PoFilterOptions(
      vendors: results[0] as List<PoVendor>,
      manufacturers: results[1] as List<PoManufacturer>,
      categories: results[2] as List<String>,
    );
  }

  Future<List<PoManufacturer>> _loadManufacturers() async {
    if (_manufacturers != null) return _manufacturers!;
    const limit = 100;
    final all = <PoManufacturer>[];
    try {
      for (int offset = 0; offset < 5000; offset += limit) {
        final r = await _dao.getManufacturers(limit: limit, offset: offset);
        if (!BillingRepository.ok(r)) break;
        final json = BillingRepository.decode(r);
        final page = BillingRepository.listOf(json is Map ? json['data'] : null);
        all.addAll(page.map((m) => PoManufacturer(
              id: m['id']?.toString() ?? '',
              code: m['code']?.toString() ?? '',
              name: m['name']?.toString() ?? '',
            )));
        if (page.length < limit) break;
      }
    } catch (_) {}
    all.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (all.isNotEmpty) _manufacturers = all;
    return all;
  }

  static const List<String> _defaultCategories = [
    'pharma',
    'fmcg',
    'surgical',
    'nutraceutical',
    'cosmetic',
  ];

  Future<List<String>> _loadCategories() async {
    if (_categories != null) return _categories!;
    try {
      final r = await _dao.getItemFieldOptions();
      if (BillingRepository.ok(r)) {
        final json = BillingRepository.decode(r);
        final data = json is Map ? json['data'] : null;
        final list = data is Map && data['item_category'] is List
            ? (data['item_category'] as List).map((e) => e.toString()).toList()
            : <String>[];
        if (list.isNotEmpty) return _categories = list;
      }
    } catch (_) {}
    return _defaultCategories;
  }

  Future<PoCatalogItem?> _catalogItem(
    String itemId, {
    ItemSearchModel? hint,
    Map<String, dynamic>? rawHint,
    double? availBase,
    double? minBase,
    double? maxBase,
    double? avgPerDay,
    bool alreadyOnOrder = false,
  }) async {
    if (itemId.isEmpty) return null;
    final raw = rawHint ?? await _billing.itemRaw(itemId);
    if (raw == null && hint == null) return null;
    final item = raw == null ? hint! : ItemSearchModel.fromJson(raw);
    final rules = _rules ?? const <String, _Rule>{};
    final rule = rules[itemId];
    final avg = avgPerDay ?? (_avgSales ?? const <String, double>{})[itemId] ?? 0.0;

    final uoms = await uomOptions(item.uomGroupId);
    final purchaseUom = _purchaseUom(raw, uoms);

    double? min = minBase;
    double? max = maxBase;
    if (min == null && rule != null) {
      min = (avg * rule.minDays).ceilToDouble();
      max = (avg * rule.maxDays).ceilToDouble();
    }

    final avail = availBase ?? await _billing.availableQty(itemId);

    String str(dynamic v) => v?.toString() ?? '';
    final itemVendor = str(raw?['default_vendor_id']).isNotEmpty
        ? str(raw?['default_vendor_id'])
        : str(raw?['preferred_vendor']);
    final taxationId = str(raw?['taxation_id']);

    return PoCatalogItem(
      item: item,
      uoms: uoms,
      purchaseUom: purchaseUom,
      availBase: avail,
      minBase: min,
      maxBase: max,
      hasRule: rule != null,
      preferredVendorId: (rule?.defaultVendorId ?? '').isNotEmpty
          ? rule!.defaultVendorId
          : itemVendor,
      hubWarehouseId: rule?.sourceWarehouseId ?? '',
      alreadyOnOrder: alreadyOnOrder,
      taxationId: taxationId,
      gstPct: (_taxPctById ?? const <String, double>{})[taxationId] ?? 0.0,
      unitPrice: BillingCalc.toDouble(
        raw?['last_purchase_rate'] ?? raw?['purchase_rate'],
      ),
      itemCategory: str(raw?['item_category']),
      manufacturerId: str(raw?['manufacturer_id'] ?? raw?['manufacturer']),
      avgSalesPerDay: avg,
    );
  }

  /// The item's purchasing unit: purchase_uom_group_line_id, else the line of purchase_uom_id,
  /// else the base line (what the backend means by "no purchasing unit").
  PoUomOption? _purchaseUom(Map<String, dynamic>? raw, List<PoUomOption> uoms) {
    if (uoms.isEmpty) return null;
    final lineId = raw?['purchase_uom_group_line_id']?.toString() ?? '';
    final uomId = raw?['purchase_uom_id']?.toString() ?? '';
    for (final u in uoms) {
      if (lineId.isNotEmpty && u.lineId == lineId) return u;
    }
    for (final u in uoms) {
      if (uomId.isNotEmpty && u.uomId == uomId) return u;
    }
    for (final u in uoms) {
      if (u.isBase) return u;
    }
    return uoms.first;
  }

  /// The units of a UOM group with their names and factor to base, cached.
  Future<List<PoUomOption>> uomOptions(String groupId) {
    if (groupId.isEmpty) return Future.value(const []);
    final pending = _uomOptions[groupId] ??= () async {
      final r = await _billingDao.getUomGroup(groupId: groupId);
      if (!BillingRepository.ok(r)) throw const ApiException('Unit lookup failed');
      final json = BillingRepository.decode(r);
      final data = json is Map ? json['data'] : null;
      final names = await _billing.uomNames();
      return BillingRepository.listOf(data is Map ? data['lines'] : null).map((l) {
        final uomId = l['uom_id']?.toString() ?? '';
        final factor = BillingCalc.toDouble(l['factor_to_base']);
        return PoUomOption(
          lineId: l['id']?.toString() ?? '',
          uomId: uomId,
          uomName: names[uomId] ?? '',
          factorToBase: factor <= 0 ? 1 : factor,
          isBase: l['is_base'] == true,
        );
      }).where((u) => u.lineId.isNotEmpty).toList();
    }();
    return pending.catchError((Object _) {
      _uomOptions.remove(groupId); // retried next time
      return <PoUomOption>[];
    });
  }

  Future<Map<String, _Rule>> _loadRules() async {
    if (_rules != null) return _rules!;
    try {
      final r = await _dao.getReplenishmentRules(warehouseId: _wid);
      if (!BillingRepository.ok(r)) return const {};
      final json = BillingRepository.decode(r);
      _rules = {
        for (final m in BillingRepository.listOf(json is Map ? json['data'] : null))
          if (m['is_active'] != false)
            m['item_id']?.toString() ?? '': _Rule(
              m['default_vendor_id']?.toString() ?? '',
              m['source_warehouse_id']?.toString() ?? '',
              BillingCalc.toDouble(m['min_days']),
              BillingCalc.toDouble(m['max_days']),
            ),
      };
      return _rules!;
    } catch (_) {
      return const {};
    }
  }

  Future<void> _loadAvgSales() async {
    if (_avgSales != null) return;
    try {
      final r = await _dao.getAverageSales(warehouseId: _wid, numDays: demandDays);
      if (!BillingRepository.ok(r)) return;
      final json = BillingRepository.decode(r);
      _avgSales = {
        for (final m in BillingRepository.listOf(json is Map ? json['data'] : null))
          m['item_id']?.toString() ?? '': BillingCalc.toDouble(
            m['average_sales_per_day'],
          ),
      };
    } catch (_) {}
  }

  Future<void> _loadTaxations() async {
    if (_taxPctById != null) return;
    try {
      final r = await _dao.getTaxations();
      if (!BillingRepository.ok(r)) return;
      final json = BillingRepository.decode(r);
      _taxPctById = {
        for (final t in BillingRepository.listOf(json is Map ? json['data'] : null))
          t['id']?.toString() ?? '': _taxationPct(t),
      };
    } catch (_) {}
  }

  /// total_tax_percentage when set, otherwise IGST (inter-state) or CGST + SGST, plus cess.
  static double _taxationPct(Map<String, dynamic> t) {
    final total = BillingCalc.toDoubleOrNull(t['total_tax_percentage']);
    if (total != null) return total;
    double n(String k) => BillingCalc.toDouble(t[k]);
    final base = t['is_inter_state'] == true
        ? n('igst_percentage')
        : n('cgst_percentage') + n('sgst_percentage');
    return base + n('cess_percentage');
  }

  ///****************************************************
  /// Vendors

  /// GET /vendors?warehouse_id – sorted by name, cached.
  Future<List<PoVendor>> vendors({bool refresh = false}) async {
    if (_vendors != null && !refresh) return _vendors!;
    final r = await _dao.getVendors(warehouseId: _wid);
    if (!BillingRepository.ok(r)) {
      throw ApiException(
        BillingRepository.messageOf(BillingRepository.decode(r), "Couldn't load vendors"),
      );
    }
    final json = BillingRepository.decode(r);
    _vendors = BillingRepository.listOf(json is Map ? json['data'] : null)
        .map(PoVendor.fromJson)
        .where((v) => v.id.isNotEmpty)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return _vendors!;
  }

  /// Loads what's needed to raise a PO to [vendor]: its GST number (from the party itself),
  /// billing + shipping addresses, the warehouse it owns (the supplier warehouse) and our own
  /// warehouse's owning party.
  Future<PoVendorSetup> setupVendor(PoVendor vendor) async {
    final results = await Future.wait<dynamic>([
      _vendorGst(vendor),
      _billing.partyAddresses(vendor.id),
      _supplierWarehouse(vendor.id),
      _buyerOwner(),
    ]);
    final v = results[0] as PoVendor;
    final addresses = results[1] as List<PartyAddressModel>;
    final wh = results[2] as (SupplierWarehouseStatus, String, String);
    return PoVendorSetup(
      vendor: v,
      billingAddresses: addresses.where((a) => a.isBilling).toList(),
      shippingAddresses: addresses.where((a) => !a.isBilling).toList(),
      warehouseStatus: wh.$1,
      supplierWarehouseId: wh.$2,
      supplierWarehouseLabel: wh.$3,
      buyerOwnerPartyId: results[3] as String,
    );
  }

  /// A typed GST number → this store's vendor with that GSTIN, else the one whose name is the
  /// GSTIN's registered (trade / legal) name; otherwise just the registered name.
  Future<GstinLookupResult> lookupGstin(String gstin) async {
    final g = gstin.trim().toUpperCase();
    final results = await Future.wait<dynamic>([
      _dao.getGstin(gstin: g).then<Map<String, dynamic>?>((r) {
        if (!BillingRepository.ok(r)) return null;
        final json = BillingRepository.decode(r);
        return json is Map ? BillingRepository.mapOf(json['data']) : null;
      }).catchError((Object _) => null),
      vendors().catchError((Object _) => <PoVendor>[]),
    ]);
    final data = results[0] as Map<String, dynamic>?;
    final list = results[1] as List<PoVendor>;
    final trade = data?['TradeName']?.toString().trim() ?? '';
    final legal = data?['LegalName']?.toString().trim() ?? '';

    PoVendor? match;
    for (final v in list) {
      if (v.gstin.toUpperCase() == g) {
        match = v;
        break;
      }
    }
    if (match == null) {
      final wanted = {trade.toLowerCase(), legal.toLowerCase()}..remove('');
      for (final v in list) {
        if (wanted.contains(v.name.trim().toLowerCase())) {
          match = v;
          break;
        }
      }
    }
    return GstinLookupResult(
      gstin: g,
      vendor: match,
      registeredName: trade.isNotEmpty ? trade : legal,
    );
  }

  Future<PoVendor> _vendorGst(PoVendor v) async {
    try {
      final responses = await Future.wait([
        _billingDao.getParty(partyId: v.id),
        _dao.getCommercialProfile(partyId: v.id),
      ]);
      final party = BillingRepository.ok(responses[0])
          ? BillingRepository.dataMap(BillingRepository.decode(responses[0]))
          : null;
      final cp = BillingRepository.ok(responses[1])
          ? BillingRepository.dataMap(BillingRepository.decode(responses[1]))
          : null;
      final gstin = party?['gstin']?.toString() ?? '';
      final regType = cp?['gst_registration_type']?.toString() ??
          party?['gst_registration_type']?.toString() ??
          '';
      return v.copyWith(
        gstin: gstin.isEmpty ? null : gstin.toUpperCase(),
        gstRegistrationType: regType.isEmpty ? null : regType,
      );
    } catch (_) {
      return v;
    }
  }

  /// The vendor's own warehouse (warehouse.owner_party_id == vendor): its single active
  /// stockist, else its single warehouse of any type. Same rule as web – never guesses.
  Future<(SupplierWarehouseStatus, String, String)> _supplierWarehouse(
    String partyId,
  ) async {
    final all = await _loadAllWarehouses();
    final owned = all
        .where((w) => w['owner_party_id']?.toString() == partyId && w['is_active'] != false)
        .toList();
    final stockists = owned.where((w) => w['warehouse_type'] == 'stockist').toList();
    final pick = stockists.length == 1
        ? stockists.first
        : (stockists.isEmpty && owned.length == 1 ? owned.first : null);
    if (pick != null) {
      final label = [pick['warehouse_code'], pick['warehouse_name']]
          .where((e) => e != null && e.toString().isNotEmpty)
          .join(' – ');
      return (SupplierWarehouseStatus.resolved, pick['id']?.toString() ?? '', label);
    }
    return (
      owned.isEmpty ? SupplierWarehouseStatus.none : SupplierWarehouseStatus.ambiguous,
      '',
      '',
    );
  }

  /// Every warehouse (GET /warehouse has no owner filter), 10 pages of 100 at a time, cached.
  Future<List<Map<String, dynamic>>> _loadAllWarehouses() {
    final pending = _allWarehouses ??= () async {
      const limit = 100;
      const parallel = 10;
      final all = <Map<String, dynamic>>[];
      for (int start = 0; start < 100000; start += limit * parallel) {
        final pages = await Future.wait(
          List.generate(parallel, (i) async {
            final r = await _dao.getWarehouses(limit: limit, offset: start + i * limit);
            if (!BillingRepository.ok(r)) {
              throw const ApiException("Couldn't load warehouses to find the vendor's warehouse");
            }
            final json = BillingRepository.decode(r);
            return BillingRepository.listOf(json is Map ? json['data'] : json);
          }),
        );
        for (final p in pages) {
          all.addAll(p);
          if (p.length < limit) return all;
        }
      }
      return all;
    }();
    return pending.catchError((Object e) {
      _allWarehouses = null; // retried on the next vendor pick
      throw e;
    });
  }

  Future<String> _buyerOwner() async {
    if (_buyerOwnerPartyId != null) return _buyerOwnerPartyId!;
    try {
      final r = await _dao.getWarehouse(warehouseId: _wid);
      if (!BillingRepository.ok(r)) return '';
      final m = BillingRepository.dataMap(BillingRepository.decode(r));
      _buyerOwnerPartyId = m?['owner_party_id']?.toString() ?? '';
      return _buyerOwnerPartyId!;
    } catch (_) {
      return '';
    }
  }

  ///****************************************************
  /// Place / send / cancel

  /// Creates the PO from the cart (POST /purchase/orders) and – unless [asDraft] – places it
  /// with the vendor (POST /purchase/orders/:id/send). A draft (or a PO whose send step
  /// failed) stays a draft on the server and can be placed from its detail screen.
  /// As on web, a draft skips the address check; everything else is checked the same.
  Future<PlacedPurchaseOrder> placeOrder({
    required PoVendorSetup setup,
    required List<PoCartItem> cart,
    required DateTime expectedDelivery,
    required String gstNumber,
    String remarks = '',
    bool asDraft = false,
  }) async {
    // Same as web: the GST Number is required, but it isn't part of the PO payload.
    if (gstNumber.trim().isEmpty) {
      throw const ApiException('Enter the vendor’s GST Number');
    }
    final problem = setup.problem(_wid, forDraft: asDraft);
    if (problem != null) throw ApiException(problem);
    if (cart.isEmpty) throw const ApiException('The cart is empty');
    final noUnit = cart.where((c) => c.uom == null).map((c) => c.itemCode).toList();
    if (noUnit.isNotEmpty) {
      throw ApiException('No UOM group set in Product Info for: ${noUnit.join(', ')}');
    }
    final noQty = cart.where((c) => c.quantity <= 0).map((c) => c.itemCode).toList();
    if (noQty.isNotEmpty) {
      throw ApiException('Enter a quantity for: ${noQty.join(', ')}');
    }

    final r = await _dao.createOrder(
      body: {
        'vendor_party_id': setup.vendor.id,
        'buyer_warehouse_id': _wid,
        'supplier_warehouse_id':
            setup.supplierWarehouseId.isEmpty ? null : setup.supplierWarehouseId,
        'created_by': AppSession.userId,
        'order_date': _apiDate.format(DateTime.now()),
        'expected_delivery_date': _apiDate.format(expectedDelivery),
        'remarks': remarks.trim().isEmpty ? null : remarks.trim(),
        'lines': cart
            .map(
              (c) => {
                'item_id': c.itemId,
                'uom_group_line_id': c.uom!.lineId,
                'quantity': BillingCalc.round4(c.quantity),
                'unit_price': BillingCalc.round2(c.unitPrice),
                'discount_percentage': 0,
                'discount_amount': 0,
                'gst_percentage': BillingCalc.round2(c.gstPct),
                'hsn_code': c.hsnCode.isEmpty ? null : c.hsnCode,
              },
            )
            .toList(),
      },
    );
    final json = BillingRepository.decode(r);
    if (!BillingRepository.ok(r)) {
      throw ApiException(
        BillingRepository.messageOf(json, 'Failed to create purchase order (${r.statusCode})'),
      );
    }
    final body = BillingRepository.dataMap(json) ?? {};
    final created = BillingRepository.mapOf(body['purchaseOrder']) ?? body;
    final id = created['id']?.toString() ?? '';
    final number = created['po_number']?.toString() ?? '';

    if (asDraft) {
      return PlacedPurchaseOrder(
        id: id,
        poNumber: number,
        sent: false,
        savedAsDraft: true,
        message: 'Purchase order ${number.isEmpty ? '' : '$number '}saved as draft',
      );
    }

    try {
      await sendOrder(
        poId: id,
        supplierWarehouseId: setup.supplierWarehouseId,
        buyerOwnerPartyId: setup.buyerOwnerPartyId,
      );
      return PlacedPurchaseOrder(
        id: id,
        poNumber: number,
        sent: true,
        message: 'Purchase order ${number.isEmpty ? '' : '$number '}placed',
      );
    } catch (e) {
      final reason = e is ApiException ? e.message : "couldn't reach the server";
      return PlacedPurchaseOrder(
        id: id,
        poNumber: number,
        sent: false,
        message: 'Purchase order $number saved as draft, but placing it failed: $reason',
      );
    }
  }

  /// POST /purchase/orders/:id/send. For an interstore PO (the vendor owns a warehouse) the
  /// backend also creates the vendor's sales order, with our warehouse's owner as customer.
  Future<String> sendOrder({
    required String poId,
    required String supplierWarehouseId,
    String? buyerOwnerPartyId,
  }) async {
    final owner = buyerOwnerPartyId ?? await _buyerOwner();
    final interstore = supplierWarehouseId.isNotEmpty;
    final r = await _dao.sendOrder(
      poId: poId,
      body: {
        'warehouse_id': _wid,
        'updated_by': AppSession.userId,
        'create_so': interstore && owner.isNotEmpty,
        if (interstore && owner.isNotEmpty) 'so_customer_id': owner,
      },
    );
    final json = BillingRepository.decode(r);
    if (!BillingRepository.ok(r)) {
      throw ApiException(
        BillingRepository.messageOf(json, 'Failed to send purchase order (${r.statusCode})'),
      );
    }
    final body = BillingRepository.dataMap(json) ?? {};
    final so = BillingRepository.mapOf(body['salesOrder']);
    return so?['so_number']?.toString() ?? '';
  }

  Future<void> cancelOrder(String poId) async {
    final r = await _dao.cancelOrder(
      poId: poId,
      body: {'warehouse_id': _wid, 'updated_by': AppSession.userId},
    );
    if (!BillingRepository.ok(r)) {
      throw ApiException(
        BillingRepository.messageOf(
          BillingRepository.decode(r),
          'Failed to cancel purchase order (${r.statusCode})',
        ),
      );
    }
  }

  ///****************************************************
  /// Helpers

  /// Runs [fn] over [input] 8 at a time (keeps a long below-min list from firing hundreds of
  /// requests at once), keeping the input order.
  static Future<List<R>> _inBatches<T, R>(
    List<T> input,
    Future<R> Function(T) fn,
  ) async {
    const size = 8;
    final out = <R>[];
    for (int i = 0; i < input.length; i += size) {
      final chunk = input.sublist(i, math.min(i + size, input.length));
      out.addAll(await Future.wait(chunk.map(fn)));
    }
    return out;
  }
}
