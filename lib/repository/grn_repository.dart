import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:pos_billing/dao/billing_dao.dart';
import 'package:pos_billing/dao/grn_dao.dart';
import 'package:pos_billing/dao/purchase_order_dao.dart';
import 'package:pos_billing/helper/app_session.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/models/billing/billing_lookup_models.dart';
import 'package:pos_billing/models/grn/grn_models.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/purchase_order_repository.dart';

/// A taxation (GET /items/taxations): total GST % and whether it is marked inter-state.
class _Taxation {
  final double pct;
  final bool isInterState;
  const _Taxation(this.pct, this.isInterState);
}

/// The GRN list plus what its stat tiles / "New GRN" sheet need.
class GrnListResult {
  final List<GrnModel> receipts;
  final List<PurchaseOrderModel> receivablePos; // POs still awaiting goods
  const GrnListResult(this.receipts, this.receivablePos);
}

/// Composes the Goods Receipt Note APIs exactly as the zota web GRN page does:
///
///  * against a PO  → POST /purchase/receipts/from-po   (lines name their PO line)
///  * standalone    → POST /purchase/receipts           (vendor + item + unit per line)
///  * shortage / damaged units → received into stock, then a DRAFT purchase return
///    (POST /purchase/returns) against the new receipt
///  * a draft receipt (inter-store, from a sales invoice) → /save to confirm, /void to discard
class GrnRepository {
  GrnRepository._();
  static final GrnRepository instance = GrnRepository._();

  final GrnDao _dao = GrnDao();
  final PurchaseOrderDao _poDao = PurchaseOrderDao();
  final BillingDao _billingDao = BillingDao();
  BillingRepository get _billing => BillingRepository.instance;
  PurchaseOrderRepository get _po => PurchaseOrderRepository.instance;

  String get _wid => AppSession.warehouseId;

  static final DateFormat _apiDate = DateFormat('yyyy-MM-dd');
  static int _keySeq = 0;
  static String newKey() => 'grn-${DateTime.now().microsecondsSinceEpoch}-${_keySeq++}';

  // caches
  Map<String, _Taxation>? _taxations;
  GrnStoreContext? _store;
  String? _storeFor;

  void clearCaches() {
    _taxations = null;
    _store = null;
    _storeFor = null;
  }

  ///****************************************************
  /// List

  /// Every GRN of this store (the API pages at 100), newest first, with vendor names and PO
  /// numbers resolved. Also returns the POs that can still be received (for "New GRN").
  Future<GrnListResult> fetchReceipts() async {
    const limit = 100;
    final all = <GrnModel>[];
    for (int offset = 0; offset < 10000; offset += limit) {
      final r = await _dao.getReceipts(warehouseId: _wid, limit: limit, offset: offset);
      final json = BillingRepository.decode(r);
      if (!BillingRepository.ok(r)) {
        throw ApiException(BillingRepository.messageOf(json, "Couldn't load goods receipts"));
      }
      final page = BillingRepository.listOf(json is Map ? json['data'] : null)
          .map(GrnModel.fromJson)
          .where((g) => g.id.isNotEmpty)
          .toList();
      all.addAll(page);
      if (page.length < limit) break;
    }
    all.sort((a, b) {
      final ad = a.created ?? a.receiptDate ?? DateTime(2000);
      final bd = b.created ?? b.receiptDate ?? DateTime(2000);
      return bd.compareTo(ad);
    });

    final results = await Future.wait<dynamic>([
      _billing.partyNames(all.map((g) => g.vendorPartyId)),
      _po.fetchOrders().catchError((Object _) => <PurchaseOrderModel>[]),
    ]);
    final names = results[0] as Map<String, String>;
    final orders = results[1] as List<PurchaseOrderModel>;
    final poNumbers = {for (final o in orders) o.id: o.poNumber};
    for (final g in all) {
      g.vendorName = names[g.vendorPartyId] ?? '';
      if (g.poNumber.isEmpty) g.poNumber = poNumbers[g.poId] ?? '';
    }
    return GrnListResult(all, orders.where((o) => poCanBeReceived(o.status)).toList());
  }

  ///****************************************************
  /// Detail

  Future<GrnDetailModel> loadReceipt(String id) async {
    final r = await _dao.getReceipt(receiptId: id, warehouseId: _wid);
    final json = BillingRepository.decode(r);
    if (!BillingRepository.ok(r)) {
      throw ApiException(BillingRepository.messageOf(json, "Couldn't load the goods receipt"));
    }
    final body = BillingRepository.dataMap(json) ?? {};
    final grn = GrnModel.fromJson(BillingRepository.mapOf(body['receipt']) ?? body);
    final lines = BillingRepository.listOf(body['lines'] ?? body['receiptLines'])
        .map(GrnLineModel.fromJson)
        .toList();

    final results = await Future.wait<dynamic>([
      _billing.partyNames([grn.vendorPartyId]),
      grn.poId.isEmpty ? Future.value('') : _poNumber(grn.poId),
      grn.status == GrnStatus.draft ? storeContext() : Future.value(null),
    ]);
    grn.vendorName = (results[0] as Map<String, String>)[grn.vendorPartyId] ?? '';
    if (grn.poNumber.isEmpty) grn.poNumber = results[1] as String;
    final store = results[2] as GrnStoreContext?;

    await Future.wait(
      lines.map((l) async {
        final raw = await _billing.itemRaw(l.itemId);
        if (raw == null) {
          l.itemName = 'Item not found';
        } else {
          final item = ItemSearchModel.fromJson(raw);
          l.itemCode = item.itemCode;
          l.itemName = item.displayName;
          final uoms = await _po.uomOptions(item.uomGroupId);
          final u = uoms.where((u) => u.lineId == l.uomGroupLineId);
          l.uomName = u.isEmpty ? '' : u.first.uomName;
        }
        if (l.batchId.isNotEmpty) {
          final b = await _batch(l.batchId, sourceWarehouseId: grn.sourceWarehouseId);
          if (b != null) {
            l.batchNumber = b.number;
            l.expiryDate = b.expiry;
          }
        }
      }),
    );

    return GrnDetailModel(
      grn: grn,
      lines: lines,
      defaultLocationId: store?.defaultLocationId ?? '',
    );
  }

  Future<String> _poNumber(String poId) async {
    try {
      final r = await _dao.getOrder(poId: poId, warehouseId: _wid);
      if (!BillingRepository.ok(r)) return '';
      final body = BillingRepository.dataMap(BillingRepository.decode(r)) ?? {};
      final order = BillingRepository.mapOf(body['order']) ?? body;
      return order['po_number']?.toString() ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Confirms a draft receipt. A draft made from a sales invoice is first corrected with the
  /// quantities on screen (PATCH – every line, whole numbers, at least 1); any other draft is
  /// confirmed exactly as it stands. Returns the warnings (lines that failed), empty when all
  /// went in.
  Future<List<String>> confirmDraft(GrnDetailModel d, Map<String, double> qtyByLine) async {
    if (d.grn.sourceWarehouseId.isNotEmpty) {
      final location = d.defaultLocationId;
      final lines = <Map<String, dynamic>>[];
      for (final l in d.lines) {
        final qty = qtyByLine[l.id] ?? l.quantity;
        final at = l.locationId.isNotEmpty ? l.locationId : location;
        if (at.isEmpty) throw const ApiException(_noBin);
        _checkWhole(qty, l.itemName, atLeastOne: true);
        lines.add({
          'pr_line_id': l.id,
          'location_id': at,
          'quantity': qty.round(),
          'rejected_quantity': l.rejectedQty.round().clamp(0, qty.round()),
        });
      }
      await _patchDraft(d.grn.id, {'lines': lines});
    }
    final confirmed = await _confirm(d.grn.id);
    return confirmed.warnings;
  }

  /// There is no void / discard for a draft receipt in the current API.
  Future<void> voidDraft(String id) async {
    throw const ApiException('A draft goods receipt can’t be voided from the app');
  }

  static const String _noBin =
      'No default receiving bin is configured for this warehouse – set one in Warehouse Info';

  /// Quantities are whole numbers in the API.
  static void _checkWhole(double qty, String name, {bool atLeastOne = false}) {
    if (qty != qty.roundToDouble()) {
      throw ApiException('The quantity for $name must be a whole number');
    }
    if (atLeastOne && qty < 1) {
      throw ApiException(
        'Every invoice item must be received (at least 1) – enter what arrived for $name, '
        'and mark any damaged units as rejected',
      );
    }
  }

  /// PATCH /purchase/receipts/:id with [changes] (only while it is a draft).
  Future<void> _patchDraft(String id, Map<String, dynamic> changes) async {
    final r = await _dao.updateDraft(
      receiptId: id,
      body: {'warehouse_id': _wid, 'updated_by': AppSession.userId, ...changes},
    );
    if (!BillingRepository.ok(r)) {
      throw ApiException(
        BillingRepository.messageOf(
          BillingRepository.decode(r),
          'Failed to update the goods receipt (${r.statusCode})',
        ),
      );
    }
  }

  /// POST /purchase/receipts/:id/save – stock comes in, the PO line closes. Lines that fail
  /// come back as warnings; if every line fails the receipt stays a draft.
  Future<({GrnModel? receipt, List<String> warnings})> _confirm(String id) async {
    final r = await _dao.saveDraft(
      receiptId: id,
      body: {'warehouse_id': _wid, 'updated_by': AppSession.userId},
    );
    final json = BillingRepository.decode(r);
    if (!BillingRepository.ok(r)) {
      throw ApiException(BillingRepository.messageOf(json, 'Failed to confirm the goods receipt'));
    }
    final body = BillingRepository.dataMap(json) ?? {};
    final receiptMap = BillingRepository.mapOf(body['receipt']);
    final receipt = receiptMap == null ? null : GrnModel.fromJson(receiptMap);
    final warnings = _failureWarnings(
      BillingRepository.listOf(body['failedLines']),
      'line(s) could not be received',
    );
    if (receipt != null && receipt.status == GrnStatus.draft) {
      warnings.add(
        'Goods receipt ${receipt.prNumber} is still a draft – open it from the GRN list to '
        'confirm it again',
      );
    }
    return (receipt: receipt, warnings: warnings);
  }

  ///****************************************************
  /// New GRN – store context, PO source, standalone products

  /// The warehouse's default receiving bin, its type and GST state – cached per warehouse.
  Future<GrnStoreContext> storeContext({bool refresh = false}) async {
    if (!refresh && _store != null && _storeFor == _wid) return _store!;
    final results = await Future.wait<dynamic>([
      _safe(_billingDao.getLocations(warehouseId: _wid)),
      _safe(_poDao.getWarehouse(warehouseId: _wid)),
    ]);
    String location = '';
    final lr = results[0] as http.Response?;
    if (lr != null && BillingRepository.ok(lr)) {
      final json = BillingRepository.decode(lr);
      for (final l in BillingRepository.listOf(json is Map ? json['data'] : null)) {
        if (l['is_default_receiving'] == true) {
          location = l['id']?.toString() ?? '';
          break;
        }
      }
    }
    bool isWarehouse = false;
    String state = '';
    final wr = results[1] as http.Response?;
    if (wr != null && BillingRepository.ok(wr)) {
      final w = BillingRepository.dataMap(BillingRepository.decode(wr)) ?? {};
      isWarehouse = w['warehouse_type']?.toString() == 'warehouse';
      state = GstState.code(w['state']?.toString(), w['tax_code']?.toString());
    }
    _store = GrnStoreContext(
      defaultLocationId: location,
      isWarehouse: isWarehouse,
      stateCode: state,
    );
    _storeFor = _wid;
    return _store!;
  }

  /// Whether the vendor supplies from the same state as this store: its default shipping
  /// address, else its billing address. null when either state is unknown.
  Future<bool?> vendorSameState(String vendorId, GrnStoreContext store) async {
    if (vendorId.isEmpty || store.stateCode.isEmpty) return null;
    try {
      final r = await _billingDao.getPartyAddresses(partyId: vendorId);
      if (!BillingRepository.ok(r)) return null;
      final json = BillingRepository.decode(r);
      final all = BillingRepository.listOf(json is Map ? json['data'] : json);
      Map<String, dynamic>? pick(String type) {
        final of = all.where((a) => (a['address_type']?.toString() ?? 'billing') == type).toList();
        if (of.isEmpty) return null;
        return of.firstWhere((a) => a['is_default'] == true, orElse: () => of.first);
      }

      final a = pick('shipping') ?? pick('billing');
      if (a == null) return null;
      final theirs = GstState.code(a['state']?.toString(), a['gstin']?.toString());
      if (theirs.isEmpty) return null;
      return theirs == store.stateCode;
    } catch (_) {
      return null;
    }
  }

  /// Web rule: same state → IGST, different states → CGST + SGST; unknown → the taxation's
  /// own is_inter_state flag (inter-state taxation → CGST + SGST), else IGST.
  static GrnGstMode gstModeFor(bool? sameState, {bool? taxationInterState}) {
    final igst = sameState ?? (taxationInterState == null ? null : !taxationInterState);
    return igst == false ? GrnGstMode.intra : GrnGstMode.inter;
  }

  /// Loads a PO for receiving: its lines with something left to receive, each prefilled with
  /// the remaining quantity, the PO rate and the item's GST. If the PO already has a draft
  /// receipt from the supplier's sales invoice, that draft is returned instead (it must be
  /// confirmed, not received afresh – web does the same).
  Future<GrnPoSource> loadPoSource(String poId) async {
    final r = await _dao.getOrder(poId: poId, warehouseId: _wid);
    final json = BillingRepository.decode(r);
    if (!BillingRepository.ok(r)) {
      throw ApiException(BillingRepository.messageOf(json, 'Failed to load purchase order'));
    }
    final body = BillingRepository.dataMap(json) ?? {};
    final order = PurchaseOrderModel.fromJson(BillingRepository.mapOf(body['order']) ?? body);
    final rawLines = BillingRepository.listOf(body['lines']);

    final results = await Future.wait<dynamic>([
      _billing.partyNames([order.vendorPartyId]),
      _draftFromInvoice(poId),
      storeContext(),
      _loadTaxations(),
    ]);
    order.vendorName = (results[0] as Map<String, String>)[order.vendorPartyId] ?? '';
    final draft = results[1] as GrnModel?;
    if (draft != null) {
      return GrnPoSource(order: order, rows: const [], gstMode: GrnGstMode.inter, pendingDraft: draft);
    }
    final store = results[2] as GrnStoreContext;
    final sameState = await vendorSameState(order.vendorPartyId, store);

    final open = rawLines.where((l) {
      final ordered = BillingCalc.toDouble(l['ordered_quantity'] ?? l['quantity']);
      final received = BillingCalc.toDouble(l['closed_quantity']);
      return BillingCalc.round4(ordered - received) > 0 &&
          (l['id']?.toString() ?? '').isNotEmpty;
    }).toList();
    final rows = await Future.wait(open.map((l) async {
      final ordered = BillingCalc.toDouble(l['ordered_quantity'] ?? l['quantity']);
      final received = BillingCalc.toDouble(l['closed_quantity']);
      final remaining = BillingCalc.round4(ordered - received);
      final itemId = l['item_id']?.toString() ?? '';
      final raw = await _billing.itemRaw(itemId);
      final item = raw == null ? null : ItemSearchModel.fromJson(raw);
      final uoms = item == null ? <PoUomOption>[] : await _po.uomOptions(item.uomGroupId);
      final uomLine = l['uom_group_line_id']?.toString() ?? '';
      final match = uoms.where((u) => u.lineId == uomLine);
      final tax = _taxations?[raw?['taxation_id']?.toString() ?? ''];
      final gst = tax?.pct ?? BillingCalc.toDoubleOrNull(l['gst_percentage']);
      return GrnReceiveRow(
        key: newKey(),
        lineId: l['id'].toString(),
        itemId: itemId,
        itemCode: item?.itemCode ?? '',
        itemName: item?.displayName ?? 'Item not found',
        hsnCode: item?.hsnCode ?? '',
        standalone: false,
        ordered: ordered,
        receivedBefore: received,
        lineRemaining: remaining,
        uoms: uoms,
        uom: match.isNotEmpty
            ? match.first
            : (uomLine.isEmpty
                  ? null
                  : PoUomOption(
                      lineId: uomLine,
                      uomId: '',
                      uomName: '',
                      factorToBase: 1,
                      isBase: false,
                    )),
        receiveQty: remaining,
        purchaseRate: BillingCalc.toDoubleOrNull(l['unit_price']),
        gstPct: gst,
        gstMode: gstModeFor(sameState, taxationInterState: tax?.isInterState),
      );
    }));
    return GrnPoSource(
      order: order,
      rows: rows,
      gstMode: gstModeFor(sameState),
    );
  }

  /// A draft receipt a sales invoice already made for this PO (inter-store), if any.
  Future<GrnModel?> _draftFromInvoice(String poId) async {
    try {
      final r = await _poDao.getOrderDocuments(poId: poId, warehouseId: _wid);
      if (!BillingRepository.ok(r)) return null;
      final body = BillingRepository.dataMap(BillingRepository.decode(r)) ?? {};
      for (final m in BillingRepository.listOf(body['receipts'])) {
        final g = GrnModel.fromJson(m);
        if (g.status == GrnStatus.draft && g.sourceWarehouseId.isNotEmpty) return g;
      }
    } catch (_) {}
    return null;
  }

  /// Products for a standalone GRN – same search the PO item picker uses (only items this
  /// store may buy), first page only.
  Future<List<PoCatalogItem>> searchProducts(String term) async {
    final q = term.trim();
    if (q.isEmpty) return [];
    final byName = await _po.browseCatalog(
      term: q,
      field: ItemSearchField.name,
      filter: PoItemFilter.none,
      limit: 20,
      offset: 0,
    );
    if (byName.items.isNotEmpty) return byName.items;
    final byCode = await _po.browseCatalog(
      term: q,
      field: ItemSearchField.code,
      filter: PoItemFilter.none,
      limit: 20,
      offset: 0,
    );
    return byCode.items;
  }

  /// A searched product as a standalone row – unit defaults to the purchasing unit (else base).
  Future<GrnReceiveRow> standaloneRow(PoCatalogItem c, {bool? sameState}) async {
    if (c.uoms.isEmpty) {
      throw ApiException(
        '${c.item.displayName} has no UOM group set up – add one on the product page first',
      );
    }
    await _loadTaxations();
    final tax = _taxations?[c.taxationId];
    return GrnReceiveRow(
      key: newKey(),
      lineId: newKey(),
      itemId: c.id,
      itemCode: c.item.itemCode,
      itemName: c.item.displayName,
      hsnCode: c.item.hsnCode,
      standalone: true,
      ordered: 0,
      receivedBefore: 0,
      lineRemaining: null,
      uoms: c.uoms,
      uom: c.purchaseUom ?? c.uoms.first,
      receiveQty: 1,
      purchaseRate: c.unitPrice > 0 ? c.unitPrice : null,
      gstPct: tax?.pct ?? (c.gstPct > 0 ? c.gstPct : null),
      gstMode: gstModeFor(sameState, taxationInterState: tax?.isInterState),
    );
  }

  /// Re-applies the vendor's state to every standalone row's GST mode (vendor changed).
  Future<void> applyVendorState(List<GrnReceiveRow> rows, bool? sameState) async {
    await _loadTaxations();
    for (final r in rows) {
      final raw = await _billing.itemRaw(r.itemId);
      final tax = _taxations?[raw?['taxation_id']?.toString() ?? ''];
      r.gstMode = gstModeFor(sameState, taxationInterState: tax?.isInterState);
    }
  }

  Future<void> _loadTaxations() async {
    if (_taxations != null) return;
    try {
      final r = await _poDao.getTaxations();
      if (!BillingRepository.ok(r)) return;
      final json = BillingRepository.decode(r);
      _taxations = {
        for (final t in BillingRepository.listOf(json is Map ? json['data'] : null))
          t['id']?.toString() ?? '': _Taxation(_taxationPct(t), t['is_inter_state'] == true),
      };
    } catch (_) {}
  }

  static double _taxationPct(Map<String, dynamic> t) {
    double n(String k) => BillingCalc.toDouble(t[k]);
    final total = n('total_tax_percentage');
    if (total > 0) return total;
    if (n('igst_percentage') > 0) return n('igst_percentage');
    return n('cgst_percentage') + n('sgst_percentage');
  }

  ///****************************************************
  /// Store transfer – receive against the supplying store's sales invoice

  /// The supplying store by its code (codes are stored upper-case: tried upper-cased first,
  /// then as typed – same as web). null when no store has that code.
  Future<GrnSourceStore?> findStore(String code) async {
    final typed = code.trim();
    if (typed.isEmpty) return null;
    for (final c in {typed.toUpperCase(), typed}) {
      final r = await _dao.getWarehouseByCode(code: c);
      if (r.statusCode == 403) {
        throw const ApiException("You don't have permission to view warehouses");
      }
      if (!BillingRepository.ok(r)) continue;
      final m = BillingRepository.dataMap(BillingRepository.decode(r));
      final id = m?['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      return GrnSourceStore(
        id: id,
        code: m?['warehouse_code']?.toString() ?? c,
        name: (m?['warehouse_name'] ?? m?['name'])?.toString() ?? '',
      );
    }
    return null;
  }

  /// Drafts the receipt from the sales invoice (POST /purchase/receipts/from-sales-invoice)
  /// and turns its lines into rows: quantity = invoiced, batch / expiry / MRP / prices from
  /// the invoice. The draft is confirmed with [saveInvoiceDraft]; until then it sits in the
  /// GRN list as a Draft (it can be confirmed there).
  Future<GrnInvoiceDraft> fetchFromSalesInvoice({
    required GrnSourceStore source,
    required String invoiceNumber,
  }) async {
    final number = invoiceNumber.trim();
    if (source.id == _wid) {
      throw const ApiException('The source store must be different from this store');
    }
    if (number.isEmpty) throw const ApiException('Enter the sales invoice number');

    final r = await _dao.createFromSalesInvoice(
      body: {
        'warehouse_id': _wid,
        'supplier_warehouse_id': source.id,
        'sales_invoice_number': number,
        'created_by': AppSession.userId,
      },
    );
    final json = BillingRepository.decode(r);
    if (!BillingRepository.ok(r)) {
      throw ApiException(
        BillingRepository.messageOf(json, 'Failed to fetch items for this sales invoice'),
      );
    }
    final body = BillingRepository.dataMap(json) ?? {};
    var receiptMap = BillingRepository.mapOf(body['receipt']) ?? body;
    var lines = BillingRepository.listOf(
      body['receiptLines'] ?? body['lines'] ?? receiptMap['lines'],
    );
    if ((receiptMap['id']?.toString() ?? '').isEmpty) {
      throw const ApiException('The invoice could not be turned into a receipt');
    }
    // the create answer doesn't always carry the lines – read the draft back
    if (lines.isEmpty) {
      final d = await _dao.getReceipt(receiptId: receiptMap['id'].toString(), warehouseId: _wid);
      if (BillingRepository.ok(d)) {
        final dBody = BillingRepository.dataMap(BillingRepository.decode(d)) ?? {};
        receiptMap = BillingRepository.mapOf(dBody['receipt']) ?? receiptMap;
        lines = BillingRepository.listOf(dBody['lines']);
      }
    }
    final receipt = GrnModel.fromJson(receiptMap);
    if (lines.isEmpty) {
      throw ApiException(
        'Draft ${receipt.prNumber} was created but its items didn’t load – open it from the '
        'GRN list to finish it',
      );
    }

    final poId = body['poId']?.toString() ?? receipt.poId;
    final results = await Future.wait<dynamic>([
      _billing.partyNames([receipt.vendorPartyId]),
      poId.isEmpty ? Future.value('') : _poNumber(poId),
      storeContext(),
    ]);
    receipt.vendorName = (results[0] as Map<String, String>)[receipt.vendorPartyId] ?? '';

    final rows = await Future.wait(
      lines.map((l) async {
        final itemId = l['item_id']?.toString() ?? '';
        final raw = await _billing.itemRaw(itemId);
        final item = raw == null ? null : ItemSearchModel.fromJson(raw);
        final uoms = item == null ? <PoUomOption>[] : await _po.uomOptions(item.uomGroupId);
        final uomLine = l['uom_group_line_id']?.toString() ?? '';
        final match = uoms.where((u) => u.lineId == uomLine);
        final batchId = l['batch_id']?.toString() ?? '';
        final batch = batchId.isEmpty
            ? null
            : await _batch(batchId, sourceWarehouseId: source.id);
        final invoiced = BillingCalc.toDouble(l['quantity']);
        final gst = BillingCalc.toDoubleOrNull(l['gst_percentage']);
        // tax-exclusive rate: purchase_rate, else unit_price with GST backed out, else unit_cost
        double? rate = BillingCalc.toDoubleOrNull(l['purchase_rate']);
        final unitPrice = BillingCalc.toDoubleOrNull(l['unit_price']);
        if (rate == null && unitPrice != null) {
          rate = BillingCalc.round2(unitPrice / (1 + (gst ?? 0) / 100));
        }
        rate ??= BillingCalc.toDoubleOrNull(l['unit_cost']);
        return GrnReceiveRow(
          key: newKey(),
          lineId: l['id']?.toString() ?? '',
          itemId: itemId,
          itemCode: item?.itemCode ?? '',
          itemName: item?.displayName ?? 'Item not found',
          hsnCode: item?.hsnCode ?? '',
          standalone: false,
          fromInvoice: true,
          ordered: invoiced,
          receivedBefore: 0,
          lineRemaining: invoiced,
          uoms: uoms,
          uom: match.isNotEmpty
              ? match.first
              : (uomLine.isEmpty
                    ? null
                    : PoUomOption(
                        lineId: uomLine,
                        uomId: '',
                        uomName: '',
                        factorToBase: 1,
                        isBase: false,
                      )),
          receiveQty: invoiced,
          batchNumber: batch?.number ?? '',
          expiryDate: batch?.expiry,
          mrp: BillingCalc.toDoubleOrNull(l['mrp']) ?? batch?.mrp,
          purchaseRate: rate,
          ptr: BillingCalc.toDoubleOrNull(l['ptr']),
          pts: BillingCalc.toDoubleOrNull(l['pts']),
          sellingPrice: BillingCalc.toDoubleOrNull(l['selling_price']),
          gstPct: gst,
          invoiceUnitPrice: unitPrice,
        );
      }),
    );
    return GrnInvoiceDraft(
      receipt: receipt,
      rows: rows.where((r) => r.lineId.isNotEmpty).toList(),
      poNumber: results[1] as String,
    );
  }

  /// Confirms a sales-invoice draft with the quantities that arrived: PATCH corrects EVERY
  /// draft line (quantity arrived, rejected part, receiving bin), then /save confirms it.
  /// Batch and prices stay the invoice's.
  Future<GrnSaveResult> saveInvoiceDraft({
    required GrnModel draft,
    required List<GrnReceiveRow> rows,
    String vendorDeliveryNumber = '',
    String remarks = '',
  }) async {
    final store = await storeContext();
    for (final r in rows) {
      _checkWhole(r.receiveQty, r.itemName, atLeastOne: true);
    }
    validate(rows, store);
    // the draft's header (delivery no. = the SI number, remarks) – sent only when changed,
    // since /save carries no header fields (web does the same)
    final deliveryNo = vendorDeliveryNumber.trim();
    final remarksText = remarks.trim();
    await _patchDraft(draft.id, {
      if (deliveryNo != draft.vendorDeliveryNumber)
        'vendor_delivery_number': deliveryNo.isEmpty ? null : deliveryNo,
      if (remarksText != draft.remarks) 'remarks': remarksText.isEmpty ? null : remarksText,
      'lines': [
        for (final row in rows)
          {
            'pr_line_id': row.lineId,
            'location_id': store.defaultLocationId,
            'quantity': row.receiveQty.round(),
            'rejected_quantity': row.shortageQty.round(),
          },
      ],
    });
    try {
      final c = await _confirm(draft.id);
      return GrnSaveResult(
        id: draft.id,
        prNumber: c.receipt?.prNumber.isNotEmpty == true ? c.receipt!.prNumber : draft.prNumber,
        warnings: c.warnings,
      );
    } on ApiException catch (e) {
      return GrnSaveResult(
        id: draft.id,
        prNumber: draft.prNumber,
        warnings: [
          'Goods receipt ${draft.prNumber} is saved as a draft, but confirming it failed: '
              '${e.message} – open it from the GRN list to confirm it.',
        ],
      );
    }
  }

  /// A batch's number / expiry / MRP – read from the supplying store first when given (an
  /// inter-store draft's batch lives there until the receipt is confirmed), then from here.
  Future<({String number, DateTime? expiry, double? mrp})?> _batch(
    String batchId, {
    String sourceWarehouseId = '',
  }) async {
    final tries = [
      if (sourceWarehouseId.isNotEmpty && sourceWarehouseId != _wid) sourceWarehouseId,
      '',
    ];
    for (final src in tries) {
      try {
        final r = await _dao.getBatch(
          batchId: batchId,
          warehouseId: _wid,
          sourceWarehouseId: src,
        );
        if (!BillingRepository.ok(r)) continue;
        final m = BillingRepository.dataMap(BillingRepository.decode(r));
        if (m == null) continue;
        return (
          number: m['batch_number']?.toString() ?? '',
          expiry: DateTime.tryParse(m['expiry_date']?.toString() ?? ''),
          mrp: BillingCalc.toDoubleOrNull(m['mrp']),
        );
      } catch (_) {}
    }
    return null;
  }

  ///****************************************************
  /// Save

  /// Checks the rows the same way web does before saving; returns the rows to receive.
  List<GrnReceiveRow> validate(List<GrnReceiveRow> rows, GrnStoreContext store) {
    final toReceive = rows.where((r) => r.receiveQty > 0).toList();
    if (toReceive.isEmpty) {
      throw const ApiException('Enter a received quantity for at least one item');
    }
    for (final r in toReceive) {
      final name = r.itemName.isEmpty ? r.itemCode : r.itemName;
      if (r.uom == null || r.uom!.lineId.isEmpty) {
        throw ApiException(
          '$name has no unit on its source line – check the purchase order or product',
        );
      }
      if ((!r.fromInvoice && r.batchNumber.trim().isEmpty) || r.expiryDate == null) {
        throw ApiException(
          r.fromInvoice
              ? 'The invoice batch of $name has no expiry date – check the batch in the source store'
              : 'Enter the batch number and expiry date for $name',
        );
      }
      if (store.defaultLocationId.isEmpty) throw const ApiException(_noBin);
      final overMrp = mrpCapError(r, store);
      if (overMrp != null) throw ApiException(overMrp);
      _checkWhole(r.receiveQty, name);
      if (r.shortageQty - r.receiveQty > 1e-9) {
        throw ApiException('Damaged / rejected quantity for $name cannot exceed its received quantity');
      }
      if (r.shortageQty != r.shortageQty.roundToDouble()) {
        throw ApiException('Damaged / rejected quantity for $name must be a whole number');
      }
    }
    // split batch rows of one PO line must not, together, overshoot what is left on it
    final allocated = <String, double>{};
    for (final r in toReceive) {
      allocated[r.lineId] = (allocated[r.lineId] ?? 0) + r.receiveQty;
    }
    for (final e in allocated.entries) {
      final line = rows.firstWhere((r) => r.lineId == e.key);
      final cap = line.lineRemaining;
      if (cap != null && e.value - cap > 1e-9) {
        throw ApiException(
          'Total received quantity for ${line.itemName} (${formatQty(e.value)}) exceeds the '
          'remaining ${formatQty(cap)}',
        );
      }
    }
    return toReceive;
  }

  /// Selling price sent for the row: a warehouse doesn't enter one – it is the purchase rate
  /// plus its GST (web: rateWithTax).
  static double? sellingPriceOf(GrnReceiveRow r, GrnStoreContext store) =>
      store.isWarehouse ? r.unitPrice : r.sellingPrice;

  /// No price may be above MRP (web: mrpCapError). null when fine.
  static String? mrpCapError(GrnReceiveRow r, GrnStoreContext store) {
    final m = r.mrp;
    if (m == null || m <= 0) return null;
    final checks = <(String, double?)>[
      ('Selling Price', sellingPriceOf(r, store)),
      ('Purchase Rate', r.purchaseRate),
      ('PTR', r.ptr),
      ('PTS', r.pts),
    ];
    for (final (label, v) in checks) {
      if (v != null && v - m > 0.004) {
        return '${r.itemName}: $label (₹${v.toStringAsFixed(2)}) cannot be more than MRP '
            '(₹${m.toStringAsFixed(2)})';
      }
    }
    return null;
  }

  /// Creates the receipt (from the PO, or standalone for [vendorId]) – the API makes a DRAFT –
  /// and confirms it with /save so the stock comes in. Damaged / rejected units go as
  /// rejected_quantity: recorded on the GRN, not added to stock.
  Future<GrnSaveResult> save({
    required GrnMode mode,
    required List<GrnReceiveRow> rows,
    String poId = '',
    String vendorId = '',
    String vendorDeliveryNumber = '',
    String remarks = '',
  }) async {
    if (mode == GrnMode.purchaseOrder && poId.isEmpty) {
      throw const ApiException('Select a purchase order');
    }
    if (mode == GrnMode.standalone) {
      if (vendorId.isEmpty) throw const ApiException('Select the vendor the goods came from');
      if (rows.isEmpty) throw const ApiException('Add at least one product');
    }
    final store = await storeContext();
    final toReceive = validate(rows, store);
    final fromPo = mode == GrnMode.purchaseOrder;
    final receiptDate = _apiDate.format(DateTime.now());

    final body = <String, dynamic>{
      'warehouse_id': _wid,
      if (fromPo) 'po_id': poId else 'vendor_party_id': vendorId,
      'receipt_date': receiptDate,
      if (vendorDeliveryNumber.trim().isNotEmpty)
        'vendor_delivery_number': vendorDeliveryNumber.trim(),
      if (remarks.trim().isNotEmpty) 'remarks': remarks.trim(),
      'created_by': AppSession.userId,
      'lines': toReceive.map((r) {
        final split = r.gstSplit;
        final selling = sellingPriceOf(r, store);
        return <String, dynamic>{
          if (fromPo)
            'po_line_id': r.lineId
          else ...{
            'item_id': r.itemId,
            'uom_group_line_id': r.uom!.lineId,
          },
          // no batch_id: receiving always creates a fresh batch via batch_details
          'batch_details': {
            'batch_number': r.batchNumber.trim(),
            'expiry_date': _apiDate.format(r.expiryDate!),
            if (r.mfgDate != null) 'manufacturing_date': _apiDate.format(r.mfgDate!),
          },
          if (r.mrp != null) 'mrp': BillingCalc.round2(r.mrp!),
          if (r.unitPrice != null) 'unit_price': r.unitPrice,
          if (r.ptr != null) 'ptr': BillingCalc.round2(r.ptr!),
          if (r.pts != null) 'pts': BillingCalc.round2(r.pts!),
          if (selling != null) 'selling_price': BillingCalc.round2(selling),
          if (r.gstPct != null) 'gst_percentage': r.gstPct,
          // only POST /purchase/receipts takes the split (from-po's schema rejects it)
          if (!fromPo && split != null) ...{
            'cgst_percentage': split.cgst,
            'sgst_percentage': split.sgst,
            'igst_percentage': split.igst,
          },
          'location_id': store.defaultLocationId,
          'quantity': r.receiveQty.round(), // whole numbers only
          'rejected_quantity': r.shortageQty.round(), // recorded, not added to stock
        };
      }).toList(),
    };

    final res = fromPo
        ? await _dao.createFromPo(body: body)
        : await _dao.createStandalone(body: body);
    final json = BillingRepository.decode(res);
    if (!BillingRepository.ok(res)) {
      throw ApiException(
        BillingRepository.messageOf(json, 'Failed to create goods receipt (${res.statusCode})'),
      );
    }
    final data = BillingRepository.dataMap(json) ?? {};
    final receipt = GrnModel.fromJson(BillingRepository.mapOf(data['receipt']) ?? {});
    final receiptLines = BillingRepository.listOf(data['receiptLines']);
    final warnings = _failureWarnings(
      BillingRepository.listOf(data['failedLines'] ?? data['failedMoves']),
      'item(s) could not be added',
    );
    if (receipt.id.isEmpty || receiptLines.isEmpty) {
      throw ApiException(
        warnings.isEmpty
            ? 'Goods receipt could not be created – no items were added'
            : 'Goods receipt could not be created – ${warnings.join(' ')}',
      );
    }

    // the create only drafts it – confirm it now. If that fails the draft stays in the GRN
    // list (with a Confirm button), so the receipt is never created twice.
    try {
      final c = await _confirm(receipt.id);
      warnings.addAll(c.warnings);
    } on ApiException catch (e) {
      warnings.add(
        'Goods receipt ${receipt.prNumber} is saved as a draft, but confirming it failed: '
        '${e.message} – open it from the GRN list to confirm it.',
      );
    }
    return GrnSaveResult(id: receipt.id, prNumber: receipt.prNumber, warnings: warnings);
  }

  static Future<http.Response?> _safe(Future<http.Response> f) async {
    try {
      return await f;
    } catch (_) {
      return null;
    }
  }

  static List<String> _failureWarnings(List<Map<String, dynamic>> failed, String what) {
    if (failed.isEmpty) return [];
    final reasons = failed
        .map((f) => f['reason']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .take(3)
        .toList();
    return ['${failed.length} $what${reasons.isEmpty ? '' : ': ${reasons.join('; ')}'}'];
  }
}
