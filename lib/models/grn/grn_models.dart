import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';

///****************************************************
/// Goods Receipt Note (GRN) – same APIs and rules as the zota web Goods Receipt Note page
/// (src/pages/purchase/GoodsReceiptNote.tsx).

enum GrnStatus {
  draft('Draft'),
  confirmed('Confirmed'),
  voided('Voided'),
  other('—');

  final String label;
  const GrnStatus(this.label);

  static GrnStatus parse(String? s) => switch (s) {
    'draft' => GrnStatus.draft,
    'confirmed' => GrnStatus.confirmed,
    'voided' => GrnStatus.voided,
    _ => GrnStatus.other,
  };
}

/// PO statuses a goods receipt can be made against (web: ELIGIBLE_PO_STATUSES).
bool poCanBeReceived(PoStatus s) =>
    s == PoStatus.sent ||
    s == PoStatus.confirmed ||
    s == PoStatus.inTransit ||
    s == PoStatus.partiallyReceived;

/// A row of GET /purchase/receipts (header only).
class GrnModel {
  final String id;
  final String prNumber;
  final String vendorPartyId;
  String vendorName; // resolved after load
  final String poId;
  String poNumber; // resolved after load
  final String sourceWarehouseId; // set on an inter-store (sales-invoice) receipt
  final DateTime? receiptDate;
  final DateTime? created;
  final String vendorDeliveryNumber;
  final GrnStatus status;
  final String remarks;

  GrnModel({
    required this.id,
    required this.prNumber,
    required this.vendorPartyId,
    required this.vendorName,
    required this.poId,
    required this.poNumber,
    required this.sourceWarehouseId,
    required this.receiptDate,
    required this.created,
    required this.vendorDeliveryNumber,
    required this.status,
    required this.remarks,
  });

  factory GrnModel.fromJson(Map<String, dynamic> j) => GrnModel(
    id: j['id']?.toString() ?? '',
    prNumber: j['pr_number']?.toString() ?? '',
    vendorPartyId: j['vendor_party_id']?.toString() ?? '',
    vendorName: '',
    poId: j['po_id']?.toString() ?? '',
    poNumber: j['po_number']?.toString() ?? '',
    sourceWarehouseId: j['source_warehouse_id']?.toString() ?? '',
    receiptDate: DateTime.tryParse(j['receipt_date']?.toString() ?? ''),
    created: DateTime.tryParse(j['created']?.toString() ?? ''),
    vendorDeliveryNumber: j['vendor_delivery_number']?.toString() ?? '',
    status: GrnStatus.parse(j['status']?.toString()),
    remarks: j['remarks']?.toString() ?? '',
  );
}

/// A line of GET /purchase/receipts/:id, with item / unit / batch resolved.
class GrnLineModel {
  final String id;
  final String itemId;
  String itemCode = '';
  String itemName = '';
  String uomName = '';
  final String uomGroupLineId;
  final String batchId;
  String batchNumber = '';
  DateTime? expiryDate;
  final String locationId;
  final double quantity;
  final double acceptedQty;
  final double rejectedQty;
  final double? unitPrice; // tax-inclusive
  final double gstPct;
  final double? mrp;

  GrnLineModel({
    required this.id,
    required this.itemId,
    required this.uomGroupLineId,
    required this.batchId,
    required this.locationId,
    required this.quantity,
    required this.acceptedQty,
    required this.rejectedQty,
    required this.unitPrice,
    required this.gstPct,
    required this.mrp,
  });

  /// unit_price is tax-inclusive; without it, purchase_rate (tax-exclusive) with GST added back
  /// – same fallback as the web detail page.
  factory GrnLineModel.fromJson(Map<String, dynamic> j) {
    final gst = BillingCalc.toDouble(j['gst_percentage']);
    double? price = BillingCalc.toDoubleOrNull(j['unit_price']);
    if (price == null) {
      final rate = BillingCalc.toDoubleOrNull(j['purchase_rate']);
      if (rate != null) price = BillingCalc.round2(rate * (1 + gst / 100));
    }
    return GrnLineModel(
      id: j['id']?.toString() ?? '',
      itemId: j['item_id']?.toString() ?? '',
      uomGroupLineId: j['uom_group_line_id']?.toString() ?? '',
      batchId: j['batch_id']?.toString() ?? '',
      locationId: j['location_id']?.toString() ?? '',
      quantity: BillingCalc.toDouble(j['quantity']),
      acceptedQty: BillingCalc.toDouble(j['accepted_quantity'] ?? j['quantity']),
      rejectedQty: BillingCalc.toDouble(j['rejected_quantity']),
      unitPrice: price,
      gstPct: gst,
      mrp: BillingCalc.toDoubleOrNull(j['mrp']),
    );
  }

  /// Accepted qty – a draft line has none accepted yet, so its quantity stands in.
  double get shownQty => acceptedQty + rejectedQty == 0 ? quantity : acceptedQty;

  /// Accepted qty × tax-inclusive unit price (web list's Total column).
  double get total => BillingCalc.round2(shownQty * (unitPrice ?? 0));
}

class GrnDetailModel {
  final GrnModel grn;
  final List<GrnLineModel> lines;
  final String defaultLocationId; // for confirming a draft (web: bin isn't selectable)

  const GrnDetailModel({
    required this.grn,
    required this.lines,
    required this.defaultLocationId,
  });

  double get total => lines.fold(0, (s, l) => s + l.total);
}

///****************************************************
/// New GRN

/// purchaseOrder – against a PO; standalone – vendor + products, no PO;
/// salesInvoice – a store transfer: the receipt is drafted from the supplying store's sales
/// invoice (items, batch, prices filled in) and confirmed here.
enum GrnMode { purchaseOrder, standalone, salesInvoice }

/// GST is charged as IGST (inter) or CGST + SGST (intra). Web rule: the vendor's supply
/// address in the SAME state as this warehouse → IGST; DIFFERENT states → CGST + SGST.
enum GrnGstMode { inter, intra }

/// One batch line being received. A PO line can be split into several rows (different
/// batches) – they share [lineId]. A standalone product has no PO line ([lineId] is local).
class GrnReceiveRow {
  final String key;
  final String lineId; // PO line id (PO mode) – local id for a standalone product
  final String itemId;
  final String itemCode;
  final String itemName;
  final String hsnCode;
  final bool standalone;
  /// A line of a sales-invoice draft: [lineId] is the draft line id; batch, expiry and prices
  /// come from the invoice and can't be changed (only the quantity that arrived can).
  final bool fromInvoice;
  final double ordered; // PO mode only
  final double receivedBefore; // PO mode only
  final double? lineRemaining; // null = no cap (standalone)
  final List<PoUomOption> uoms;
  PoUomOption? uom;

  double receiveQty;
  double shortageQty; // shortage / damaged → drafted as a purchase return after saving
  String batchNumber;
  DateTime? expiryDate;
  DateTime? mfgDate;
  double? mrp;
  double? purchaseRate; // tax-exclusive ("Final PR" on web)
  double? ptr;
  double? pts;
  double? sellingPrice;
  double? gstPct; // total rate
  GrnGstMode gstMode;
  /// Tax-inclusive unit price exactly as the sales invoice line has it (invoice rows only) –
  /// used as is, so the GRN total matches the invoice to the paisa.
  final double? invoiceUnitPrice;

  GrnReceiveRow({
    required this.key,
    required this.lineId,
    required this.itemId,
    required this.itemCode,
    required this.itemName,
    required this.hsnCode,
    required this.standalone,
    this.fromInvoice = false,
    required this.ordered,
    required this.receivedBefore,
    required this.lineRemaining,
    required this.uoms,
    required this.uom,
    required this.receiveQty,
    this.shortageQty = 0,
    this.batchNumber = '',
    this.expiryDate,
    this.mfgDate,
    this.mrp,
    this.purchaseRate,
    this.ptr,
    this.pts,
    this.sellingPrice,
    this.gstPct,
    this.gstMode = GrnGstMode.inter,
    this.invoiceUnitPrice,
  });

  GrnReceiveRow copy({String? key, bool blankBatch = false}) => GrnReceiveRow(
    key: key ?? this.key,
    lineId: lineId,
    itemId: itemId,
    itemCode: itemCode,
    itemName: itemName,
    hsnCode: hsnCode,
    standalone: standalone,
    fromInvoice: fromInvoice,
    ordered: ordered,
    receivedBefore: receivedBefore,
    lineRemaining: lineRemaining,
    uoms: uoms,
    uom: uom,
    receiveQty: receiveQty,
    shortageQty: blankBatch ? 0 : shortageQty,
    batchNumber: blankBatch ? '' : batchNumber,
    expiryDate: blankBatch ? null : expiryDate,
    mfgDate: blankBatch ? null : mfgDate,
    mrp: mrp,
    purchaseRate: purchaseRate,
    ptr: ptr,
    pts: pts,
    sellingPrice: sellingPrice,
    gstPct: gstPct,
    gstMode: gstMode,
    invoiceUnitPrice: invoiceUnitPrice,
  );

  String get uomName => uom?.uomName ?? '';

  /// The backend takes a TAX-INCLUSIVE unit_price: purchase rate + GST, to 2 dp (an invoice
  /// line keeps the invoice's own).
  double? get unitPrice {
    if (invoiceUnitPrice != null) return invoiceUnitPrice;
    final rate = purchaseRate;
    if (rate == null) return null;
    return BillingCalc.round2(rate * (1 + (gstPct ?? 0) / 100));
  }

  /// Unit price × received qty.
  double get lineTotal => BillingCalc.round2(receiveQty * (unitPrice ?? 0));

  bool get needsBatch =>
      receiveQty > 0 &&
      ((!fromInvoice && batchNumber.trim().isEmpty) || expiryDate == null);

  /// CGST / SGST / IGST split of [gstPct] for the standalone payload (null without a rate).
  ({double cgst, double sgst, double igst})? get gstSplit {
    final g = gstPct;
    if (g == null) return null;
    return gstMode == GrnGstMode.inter
        ? (cgst: 0.0, sgst: 0.0, igst: g)
        : (cgst: BillingCalc.round4(g / 2), sgst: BillingCalc.round4(g / 2), igst: 0.0);
  }
}

/// Store facts the GRN form needs (web reads them off the active warehouse).
class GrnStoreContext {
  final String defaultLocationId; // the warehouse's default receiving bin
  final bool isWarehouse; // warehouse_type == 'warehouse' → selling price = rate + GST
  final String stateCode; // two-digit GST state code ('' when unknown)

  const GrnStoreContext({
    required this.defaultLocationId,
    required this.isWarehouse,
    required this.stateCode,
  });
}

/// A purchase order loaded for receiving.
class GrnPoSource {
  final PurchaseOrderModel order;
  final List<GrnReceiveRow> rows; // only lines with something left to receive
  final GrnGstMode gstMode;
  final GrnModel? pendingDraft; // the PO already has a draft receipt from a sales invoice

  const GrnPoSource({
    required this.order,
    required this.rows,
    required this.gstMode,
    this.pendingDraft,
  });
}

/// The supplying store of a store transfer (GET /warehouse/code/{code}).
class GrnSourceStore {
  final String id;
  final String code;
  final String name;

  const GrnSourceStore({required this.id, required this.code, required this.name});

  String get label =>
      code.isNotEmpty && code != name ? (name.isEmpty ? code : '$name ($code)') : name;
}

/// A receipt drafted from a sales invoice, with its lines as editable rows.
class GrnInvoiceDraft {
  final GrnModel receipt;
  final List<GrnReceiveRow> rows;
  final String poNumber; // the buyer PO the invoice traces back to, if any

  const GrnInvoiceDraft({required this.receipt, required this.rows, this.poNumber = ''});
}

/// What saving a GRN produced.
class GrnSaveResult {
  final String id;
  final String prNumber;
  final List<String> warnings;

  const GrnSaveResult({required this.id, required this.prNumber, this.warnings = const []});
}

///****************************************************
/// GST state codes (web: src/utils/printStore.ts gstStateCode)

class GstState {
  GstState._();

  static const Map<String, String> _codes = {
    'jammu and kashmir': '01', 'himachal pradesh': '02', 'punjab': '03', 'chandigarh': '04',
    'uttarakhand': '05', 'haryana': '06', 'delhi': '07', 'rajasthan': '08',
    'uttar pradesh': '09', 'bihar': '10', 'sikkim': '11', 'arunachal pradesh': '12',
    'nagaland': '13', 'manipur': '14', 'mizoram': '15', 'tripura': '16', 'meghalaya': '17',
    'assam': '18', 'west bengal': '19', 'jharkhand': '20', 'odisha': '21',
    'chhattisgarh': '22', 'madhya pradesh': '23', 'gujarat': '24',
    'dadra and nagar haveli and daman and diu': '26', 'maharashtra': '27', 'karnataka': '29',
    'goa': '30', 'lakshadweep': '31', 'kerala': '32', 'tamil nadu': '33', 'puducherry': '34',
    'andaman and nicobar islands': '35', 'telangana': '36', 'andhra pradesh': '37',
    'ladakh': '38',
  };

  /// From the state name (plain or "Name (36)"), else the GSTIN's first two digits.
  static String code(String? state, [String? gstin]) {
    final name = (state ?? '').trim();
    final tagged = RegExp(r'\((\d{2})\)\s*$').firstMatch(name)?.group(1);
    if (tagged != null) return tagged;
    final bare = name.replaceAll(RegExp(r'\s*\(\d{2}\)\s*$'), '').toLowerCase();
    final byName = _codes[bare];
    if (byName != null) return byName;
    final g = (gstin ?? '').trim();
    if (RegExp(r'^\d{2}').hasMatch(g)) return g.substring(0, 2);
    return '';
  }
}
