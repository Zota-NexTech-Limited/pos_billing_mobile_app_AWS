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
          final b = await _billing.batchInfo(l.batchId);
          if (b != null) {
            l.batchNumber = b.batchNumber;
            l.expiryDate = b.expiryDate;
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

  /// Confirms a draft receipt (inter-store, drafted from the supplier's sales invoice) with the
  /// quantities on screen. Returns the warnings (lines that failed), empty when all went in.
  Future<List<String>> confirmDraft(GrnDetailModel d, Map<String, double> qtyByLine) async {
    final lines = d.lines.map((l) {
      final location = l.locationId.isNotEmpty ? l.locationId : d.defaultLocationId;
      return (l, location);
    }).toList();
    if (lines.any((e) => e.$2.isEmpty)) {
      throw const ApiException(
        'No default receiving bin is configured for this warehouse – set one in Warehouse Info',
      );
    }
    final r = await _dao.saveDraft(
      receiptId: d.grn.id,
      body: {
        'warehouse_id': _wid,
        'updated_by': AppSession.userId,
        'lines': [
          for (final (l, location) in lines)
            {
              'pr_line_id': l.id,
              'location_id': location,
              'quantity': BillingCalc.round4(qtyByLine[l.id] ?? l.quantity),
              'rejected_quantity': BillingCalc.round4(l.rejectedQty),
            },
        ],
      },
    );
    final json = BillingRepository.decode(r);
    if (!BillingRepository.ok(r)) {
      throw ApiException(BillingRepository.messageOf(json, 'Failed to save the goods receipt'));
    }
    final body = BillingRepository.dataMap(json) ?? {};
    final failed = BillingRepository.listOf(body['failedLines']);
    return _failureWarnings(failed, 'line(s) could not be saved');
  }

  Future<void> voidDraft(String id) async {
    final r = await _dao.voidReceipt(
      receiptId: id,
      body: {'warehouse_id': _wid, 'updated_by': AppSession.userId},
    );
    if (!BillingRepository.ok(r)) {
      throw ApiException(
        BillingRepository.messageOf(BillingRepository.decode(r), 'Failed to void goods receipt'),
      );
    }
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
      if (r.batchNumber.trim().isEmpty || r.expiryDate == null) {
        throw ApiException('Enter the batch number and expiry date for $name');
      }
      if (store.defaultLocationId.isEmpty) {
        throw const ApiException(
          'No default receiving bin is configured for this warehouse – set one in Warehouse Info',
        );
      }
      final overMrp = mrpCapError(r, store);
      if (overMrp != null) throw ApiException(overMrp);
      if (r.shortageQty - r.receiveQty > 1e-9) {
        throw ApiException('Shortage / damaged quantity for $name cannot exceed its received quantity');
      }
      if (r.shortageQty != r.shortageQty.roundToDouble()) {
        throw ApiException('Shortage / damaged quantity for $name must be a whole number');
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

  /// Creates the receipt (from the PO, or standalone for [vendorId]) and drafts the purchase
  /// return for any shortage / damaged units.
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
          'quantity': BillingCalc.round4(r.receiveQty),
          // shortage / damaged goes on a draft purchase return instead
          'rejected_quantity': 0,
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
      BillingRepository.listOf(data['failedMoves']),
      'item(s) could not be received',
    );
    if (receiptLines.isEmpty) {
      throw ApiException(
        warnings.isEmpty
            ? 'Goods receipt could not be created – no items were received'
            : 'Goods receipt could not be created – ${warnings.join(' ')}',
      );
    }

    final returnNote = await _draftShortageReturn(
      receipt: receipt,
      receiptLines: receiptLines,
      sent: toReceive,
      returnDate: receiptDate,
    );
    if (returnNote != null) warnings.add(returnNote);
    return GrnSaveResult(id: receipt.id, prNumber: receipt.prNumber, warnings: warnings);
  }

  /// Shortage / damaged units are received like the rest and then put on a DRAFT purchase
  /// return against this GRN, so the supplier can be debited (web: draftShortageReturn).
  /// Returns a message for the user, or null when there was nothing to return.
  Future<String?> _draftShortageReturn({
    required GrnModel receipt,
    required List<Map<String, dynamic>> receiptLines,
    required List<GrnReceiveRow> sent,
    required String returnDate,
  }) async {
    final short = sent.where((r) => r.shortageQty > 0).toList();
    if (short.isEmpty) return null;
    if (receipt.status != GrnStatus.confirmed) {
      return 'Shortage / damaged items were not added to a purchase return – goods receipt '
          '${receipt.prNumber} is not confirmed yet';
    }
    // pair each row with the GRN line it became: PO line (or item + unit) and quantity
    final used = <String>{};
    Map<String, dynamic>? lineFor(GrnReceiveRow r) {
      for (final l in receiptLines) {
        final id = l['id']?.toString() ?? '';
        if (id.isEmpty || used.contains(id)) continue;
        final lineUom = l['uom_group_line_id']?.toString() ?? '';
        final sameLine = r.standalone
            ? l['item_id']?.toString() == r.itemId &&
                  (lineUom.isEmpty || lineUom == r.uom?.lineId)
            : l['po_line_id']?.toString() == r.lineId;
        final sameQty = (BillingCalc.toDouble(l['quantity']) - r.receiveQty).abs() < 1e-9;
        if (sameLine && sameQty) {
          used.add(id);
          return l;
        }
      }
      return null;
    }

    final moves = <Map<String, dynamic>>[];
    for (final r in short) {
      final line = lineFor(r);
      final lineUom = line?['uom_group_line_id']?.toString() ?? '';
      final uom = lineUom.isNotEmpty ? lineUom : (r.uom?.lineId ?? '');
      if (line == null || uom.isEmpty) continue;
      final lineLocation = line['location_id']?.toString() ?? '';
      moves.add({
        'base_line_id': line['id'].toString(),
        'location_id': lineLocation.isNotEmpty ? lineLocation : (_store?.defaultLocationId ?? ''),
        'uom_group_line_id': uom,
        'quantity': r.shortageQty,
        'reason': 'Shortage / damaged on GRN ${receipt.prNumber}',
      });
    }
    final unmatched = short.length - moves.length;
    final notes = <String>[
      if (unmatched > 0)
        '$unmatched shortage / damaged item(s) could not be matched to a GRN line – add them '
            'to a purchase return manually',
    ];
    if (moves.isEmpty) return notes.join(' ');
    try {
      final r = await _dao.createPurchaseReturn(
        body: {
          'warehouse_id': _wid,
          'base': {'type': 'PR', 'id': receipt.id},
          'return_date': returnDate,
          'remarks': 'Shortage / damaged on GRN ${receipt.prNumber}',
          'created_by': AppSession.userId,
          'moves': moves,
        },
      );
      final json = BillingRepository.decode(r);
      if (!BillingRepository.ok(r)) {
        notes.add(
          'The shortage / damaged purchase return could not be drafted: '
          '${BillingRepository.messageOf(json, 'unknown error')}',
        );
      } else {
        final body = BillingRepository.dataMap(json) ?? {};
        notes.addAll(
          _failureWarnings(
            BillingRepository.listOf(body['failedMoves']),
            'shortage / damaged item(s) could not be added to the purchase return',
          ),
        );
        final prt = BillingRepository.mapOf(body['purchaseReturn'])?['prt_number']?.toString();
        if (prt != null && prt.isNotEmpty) {
          notes.add('Shortage / damaged items saved as draft purchase return $prt');
        }
      }
    } catch (_) {
      notes.add("The shortage / damaged purchase return could not be drafted – couldn't reach the server");
    }
    return notes.join(' ');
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
