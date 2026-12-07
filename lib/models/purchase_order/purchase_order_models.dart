import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/models/billing/billing_lookup_models.dart';

/// Formats a quantity without trailing zeros: 12 → "12", 2.5 → "2.5".
String formatQty(double? v) {
  if (v == null) return '—';
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  return v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
}

///****************************************************
/// Units

/// One unit an item can be bought in – a line of its UOM group (GET /items/uom-groups/:id).
/// [factorToBase] = how many base (loose) units one of this unit holds.
class PoUomOption {
  final String lineId; // uom_group_line_id – what the PO line sends
  final String uomId;
  final String uomName;
  final double factorToBase;
  final bool isBase;

  const PoUomOption({
    required this.lineId,
    required this.uomId,
    required this.uomName,
    required this.factorToBase,
    required this.isBase,
  });

  factory PoUomOption.fromJson(Map<String, dynamic> j) => PoUomOption(
    lineId: j['line_id']?.toString() ?? '',
    uomId: j['uom_id']?.toString() ?? '',
    uomName: j['uom_name']?.toString() ?? '',
    factorToBase: BillingCalc.toDouble(j['factor_to_base']) <= 0
        ? 1
        : BillingCalc.toDouble(j['factor_to_base']),
    isBase: j['is_base'] == true,
  );

  Map<String, dynamic> toJson() => {
    'line_id': lineId,
    'uom_id': uomId,
    'uom_name': uomName,
    'factor_to_base': factorToBase,
    'is_base': isBase,
  };

  /// Base units → this unit.
  double fromBase(double base) => base / factorToBase;
}

///****************************************************
/// Catalogue (what the item tiles show)

/// An item as the PO tiles show it: code, stock and min / max at this store, all in the
/// item's purchasing unit, plus everything the cart line needs.
class PoCatalogItem {
  final ItemSearchModel item;
  final List<PoUomOption> uoms;
  final PoUomOption? purchaseUom; // item's purchasing unit (falls back to base)
  final double? availBase; // available stock (quantity − reserved), base units
  final double? minBase; // min level, base units (null = no min-max rule)
  final double? maxBase; // max level, base units
  final bool hasRule;
  final String preferredVendorId; // rule's default_vendor_id, else the item's own
  final String hubWarehouseId; // rule says "replenish from this hub" (a transfer, not a PO)
  final bool alreadyOnOrder; // an open PO / inbound transfer already covers it
  final String taxationId;
  final double gstPct;
  final double unitPrice; // last purchase rate when known, else 0
  final String itemCategory; // pharma / fmcg / …
  final String manufacturerId;
  final double avgSalesPerDay; // base units, last 30 days (0 when unknown)

  const PoCatalogItem({
    required this.item,
    required this.uoms,
    required this.purchaseUom,
    required this.availBase,
    required this.minBase,
    required this.maxBase,
    required this.hasRule,
    required this.preferredVendorId,
    required this.hubWarehouseId,
    required this.alreadyOnOrder,
    required this.taxationId,
    required this.gstPct,
    required this.unitPrice,
    this.itemCategory = '',
    this.manufacturerId = '',
    this.avgSalesPerDay = 0,
  });

  String get id => item.id;
  bool get isBelowMin =>
      minBase != null && availBase != null && availBase! < minBase!;
  bool get fromHub => hubWarehouseId.isNotEmpty;

  double? _inUom(double? base) =>
      base == null ? null : (purchaseUom?.fromBase(base) ?? base);

  double? get availInUom => _inUom(availBase);
  double? get minInUom => _inUom(minBase);
  double? get maxInUom => _inUom(maxBase);
  String get uomName => purchaseUom?.uomName ?? item.uomName;

  /// Order up to max: (max − available), in the purchasing unit, rounded up. 1 when there is
  /// no rule (the user types the quantity).
  double get suggestedQty {
    if (maxBase == null) return 1;
    final need = maxBase! - (availBase ?? 0);
    if (need <= 0) return 1;
    final inUom = purchaseUom?.fromBase(need) ?? need;
    return inUom.ceilToDouble();
  }
}

///****************************************************
/// Item picker filters

enum MinMaxFilter {
  any('Any'),
  withLevel('Has min-max level'),
  withoutLevel('No min-max level');

  final String label;
  const MinMaxFilter(this.label);
}

/// The filters of the PO item picker. Everything here is possible with today's APIs:
///   category / manufacturer      → GET /items (item_category, manufacturer_id) or
///                                  GET /items/search (manufacturer_name)
///   molecule                     → GET /items/search (molecule_name)
///   vendor                       → min-max levels' default vendor (+ the item's own default
///                                  vendor on the loaded items)
///   has / no min-max level       → GET /warehouse/:id/replenishment-rules
///   near expiry                  → GET /inventory/batches/expiring
///   fast moving (sort)           → GET /warehouse/replenishment/average-sales
class PoItemFilter {
  final String vendorId;
  final String vendorName;
  final String category;
  final String manufacturerId;
  final String manufacturerName;
  final String molecule;
  final MinMaxFilter minMax;
  final int? nearExpiryDays; // null = off
  final bool fastMoving; // sort by average daily sales, highest first

  const PoItemFilter({
    this.vendorId = '',
    this.vendorName = '',
    this.category = '',
    this.manufacturerId = '',
    this.manufacturerName = '',
    this.molecule = '',
    this.minMax = MinMaxFilter.any,
    this.nearExpiryDays,
    this.fastMoving = false,
  });

  static const PoItemFilter none = PoItemFilter();

  int get activeCount =>
      (vendorId.isNotEmpty ? 1 : 0) +
      (category.isNotEmpty ? 1 : 0) +
      (manufacturerId.isNotEmpty ? 1 : 0) +
      (molecule.trim().isNotEmpty ? 1 : 0) +
      (minMax != MinMaxFilter.any ? 1 : 0) +
      (nearExpiryDays != null ? 1 : 0) +
      (fastMoving ? 1 : 0);

  bool get isEmpty => activeCount == 0;

  /// Filters that need a list of item ids built on the phone (no server-side filter exists).
  bool get needsIdList =>
      vendorId.isNotEmpty ||
      minMax == MinMaxFilter.withLevel ||
      nearExpiryDays != null ||
      fastMoving;

  /// A stable key – the phone caches the id list built for it.
  String get key => [
    vendorId,
    category,
    manufacturerId,
    molecule.trim().toLowerCase(),
    minMax.name,
    nearExpiryDays ?? '',
    fastMoving,
  ].join('|');

  /// Short chips for the active filters ("Vendor: ABC", "Fast moving" …).
  List<String> get chips => [
    if (vendorId.isNotEmpty) 'Vendor: $vendorName',
    if (category.isNotEmpty) 'Category: ${categoryLabel(category)}',
    if (manufacturerId.isNotEmpty) 'Mfr: $manufacturerName',
    if (molecule.trim().isNotEmpty) 'Molecule: ${molecule.trim()}',
    if (minMax != MinMaxFilter.any) minMax.label,
    if (nearExpiryDays != null) 'Expiring in $nearExpiryDays days',
    if (fastMoving) 'Fast moving first',
  ];

  static String categoryLabel(String c) => switch (c) {
    'fmcg' => 'FMCG',
    '' => '',
    _ => c[0].toUpperCase() + c.substring(1),
  };
}

/// A manufacturer for the filter dropdown (GET /items/manufacturers).
class PoManufacturer {
  final String id;
  final String code;
  final String name;
  const PoManufacturer({required this.id, required this.code, required this.name});
}

/// What the filter sheet chooses from.
class PoFilterOptions {
  final List<PoVendor> vendors;
  final List<PoManufacturer> manufacturers;
  final List<String> categories;
  const PoFilterOptions({
    required this.vendors,
    required this.manufacturers,
    required this.categories,
  });
}

/// One page of item tiles. [nextOffset] is where the next page starts – for the server lists
/// it is offset + limit; for the lists built on the phone it is how far the scan got.
class PoCatalogPage {
  final List<PoCatalogItem> items;
  final int nextOffset;
  final bool hasMore;
  const PoCatalogPage({required this.items, required this.nextOffset, required this.hasMore});
}

///****************************************************
/// Cart (the draft)

/// One line in the PO cart. Kept on the phone (see PoCartStore) until a vendor is picked and
/// the order is placed – the cart IS the draft.
class PoCartItem {
  final String itemId;
  final String itemCode;
  final String itemName;
  final String hsnCode;
  final List<PoUomOption> uoms;
  PoUomOption? uom;
  double quantity;
  double unitPrice;
  double gstPct;
  final String preferredVendorId;
  final double? availBase;
  final double? minBase;
  final double? maxBase;

  PoCartItem({
    required this.itemId,
    required this.itemCode,
    required this.itemName,
    required this.hsnCode,
    required this.uoms,
    required this.uom,
    required this.quantity,
    required this.unitPrice,
    required this.gstPct,
    required this.preferredVendorId,
    required this.availBase,
    required this.minBase,
    required this.maxBase,
  });

  factory PoCartItem.fromCatalog(PoCatalogItem c, {double? quantity}) =>
      PoCartItem(
        itemId: c.id,
        itemCode: c.item.itemCode,
        itemName: c.item.displayName,
        hsnCode: c.item.hsnCode,
        uoms: c.uoms,
        uom: c.purchaseUom,
        quantity: quantity ?? c.suggestedQty,
        unitPrice: c.unitPrice,
        gstPct: c.gstPct,
        preferredVendorId: c.preferredVendorId,
        availBase: c.availBase,
        minBase: c.minBase,
        maxBase: c.maxBase,
      );

  factory PoCartItem.fromJson(Map<String, dynamic> j) {
    final uoms = (j['uoms'] is List ? j['uoms'] as List : const [])
        .whereType<Map>()
        .map((e) => PoUomOption.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final uomLine = j['uom_line_id']?.toString() ?? '';
    final match = uoms.where((u) => u.lineId == uomLine);
    return PoCartItem(
      itemId: j['item_id']?.toString() ?? '',
      itemCode: j['item_code']?.toString() ?? '',
      itemName: j['item_name']?.toString() ?? '',
      hsnCode: j['hsn_code']?.toString() ?? '',
      uoms: uoms,
      uom: match.isEmpty ? (uoms.isEmpty ? null : uoms.first) : match.first,
      quantity: BillingCalc.toDouble(j['quantity']),
      unitPrice: BillingCalc.toDouble(j['unit_price']),
      gstPct: BillingCalc.toDouble(j['gst_pct']),
      preferredVendorId: j['preferred_vendor_id']?.toString() ?? '',
      availBase: BillingCalc.toDoubleOrNull(j['avail_base']),
      minBase: BillingCalc.toDoubleOrNull(j['min_base']),
      maxBase: BillingCalc.toDoubleOrNull(j['max_base']),
    );
  }

  Map<String, dynamic> toJson() => {
    'item_id': itemId,
    'item_code': itemCode,
    'item_name': itemName,
    'hsn_code': hsnCode,
    'uoms': uoms.map((u) => u.toJson()).toList(),
    'uom_line_id': uom?.lineId,
    'quantity': quantity,
    'unit_price': unitPrice,
    'gst_pct': gstPct,
    'preferred_vendor_id': preferredVendorId,
    'avail_base': availBase,
    'min_base': minBase,
    'max_base': maxBase,
  };

  double? _inUom(double? base) =>
      base == null ? null : (uom?.fromBase(base) ?? base);
  double? get availInUom => _inUom(availBase);
  double? get minInUom => _inUom(minBase);
  double? get maxInUom => _inUom(maxBase);
  String get uomName => uom?.uomName ?? '';

  double get taxable => quantity * unitPrice;
  double get tax => taxable * gstPct / 100;
  double get total => taxable + tax;
}

///****************************************************
/// Vendors

/// A row of GET /vendors (parties that supply this store).
class PoVendor {
  final String id;
  final String code;
  final String name;
  final String gstin;
  final String gstRegistrationType;
  final bool isInterCompany;
  final String phone;

  const PoVendor({
    required this.id,
    required this.code,
    required this.name,
    required this.gstin,
    required this.gstRegistrationType,
    required this.isInterCompany,
    required this.phone,
  });

  factory PoVendor.fromJson(Map<String, dynamic> j) {
    final company = j['company_name']?.toString() ?? '';
    final person = '${j['first_name'] ?? ''} ${j['last_name'] ?? ''}'.trim();
    final code = j['party_code']?.toString() ?? '';
    return PoVendor(
      id: j['id']?.toString() ?? '',
      code: code,
      name: company.isNotEmpty ? company : (person.isNotEmpty ? person : code),
      gstin: (j['gstin']?.toString() ?? '').toUpperCase(),
      gstRegistrationType: j['gst_registration_type']?.toString() ?? '',
      isInterCompany: j['is_inter_company'] == true,
      phone: j['phone_primary']?.toString() ?? '',
    );
  }

  PoVendor copyWith({String? gstin, String? gstRegistrationType}) => PoVendor(
    id: id,
    code: code,
    name: name,
    gstin: gstin ?? this.gstin,
    gstRegistrationType: gstRegistrationType ?? this.gstRegistrationType,
    isInterCompany: isInterCompany,
    phone: phone,
  );
}

/// GST number / type on the PO's vendor step – same rules and options as the web PO form.
class PoGst {
  PoGst._();

  /// 15 characters: state code, PAN, entity no., Z, check digit (web's GSTIN_REGEX).
  static final RegExp regex = RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][0-9A-Z]Z[0-9A-Z]$');

  static bool isValid(String v) => regex.hasMatch(v.trim().toUpperCase());

  static const List<String> typeOptions = [
    'Registered Regular',
    'Registered Composition',
    'Unregistered',
    'SEZ',
  ];

  /// party.gst_registration_type → GST Type option ('' when unknown).
  static String typeFor(String registrationType) => switch (registrationType) {
    'registered' => 'Registered Regular',
    'composition' => 'Registered Composition',
    'unregistered' => 'Unregistered',
    'sez' => 'SEZ',
    _ => '',
  };
}

/// What a typed GST number turned up: a vendor of this store with that GSTIN (or registered
/// name), else just the registered name (GET /gstin/:number).
class GstinLookupResult {
  final String gstin;
  final PoVendor? vendor;
  final String registeredName;

  const GstinLookupResult({
    required this.gstin,
    required this.vendor,
    required this.registeredName,
  });
}

/// Where the selected vendor's own (supplier) warehouse lookup ended – same rules as web:
///   resolved  – the vendor owns exactly one stockist (or exactly one warehouse)
///   none      – it owns no warehouse (an external vendor → supplier_warehouse_id null)
///   ambiguous – several warehouses and not exactly one stockist (blocks the PO)
enum SupplierWarehouseStatus { resolved, none, ambiguous }

/// Everything the vendor step needs to place the PO, and why it can't (if it can't).
class PoVendorSetup {
  final PoVendor vendor;
  final List<PartyAddressModel> billingAddresses;
  final List<PartyAddressModel> shippingAddresses;
  final SupplierWarehouseStatus warehouseStatus;
  final String supplierWarehouseId;
  final String supplierWarehouseLabel;
  final String buyerOwnerPartyId; // our warehouse's owning party (sales-order customer)

  const PoVendorSetup({
    required this.vendor,
    required this.billingAddresses,
    required this.shippingAddresses,
    required this.warehouseStatus,
    required this.supplierWarehouseId,
    required this.supplierWarehouseLabel,
    required this.buyerOwnerPartyId,
  });

  PartyAddressModel? get payTo =>
      billingAddresses.isEmpty ? null : billingAddresses.first;
  PartyAddressModel? get shipTo =>
      shippingAddresses.isEmpty ? null : shippingAddresses.first;

  /// Why this vendor can't take the PO, or null when it's fine. (The GST number is checked
  /// separately – it's an input on the vendor step, as on web.)
  /// [forDraft] – a draft may still miss addresses (web allows that too); they're needed
  /// only when the PO is placed.
  String? problem(String activeWarehouseId, {bool forDraft = false}) {
    switch (warehouseStatus) {
      case SupplierWarehouseStatus.ambiguous:
        return '${vendor.name} owns several warehouses but not exactly one stockist – '
            'can’t tell which one supplies this PO. Fix the warehouse types on the web.';
      case SupplierWarehouseStatus.none:
        if (vendor.isInterCompany) {
          return '${vendor.name} is an inter-company vendor but owns no stockist warehouse.';
        }
        break;
      case SupplierWarehouseStatus.resolved:
        if (supplierWarehouseId == activeWarehouseId) {
          return 'The vendor’s warehouse is your own store – use a stock transfer instead.';
        }
    }
    if (forDraft) return null;
    if (payTo == null) return 'Add a billing (Pay To) address for ${vendor.name} in Party.';
    if (shipTo == null) return 'Add a shipping address for ${vendor.name} in Party.';
    return null;
  }
}

///****************************************************
/// Purchase orders

enum PoStatus {
  draft('Draft'),
  sent('Sent'),
  confirmed('Confirmed'),
  inTransit('In Transit'),
  partiallyReceived('Partially Received'),
  received('Received'),
  closed('Closed'),
  cancelled('Cancelled'),
  voided('Voided'),
  other('—');

  final String label;
  const PoStatus(this.label);

  static PoStatus parse(String? s) => switch (s) {
    'draft' => PoStatus.draft,
    'sent' => PoStatus.sent,
    'confirmed' => PoStatus.confirmed,
    'in_transit' => PoStatus.inTransit,
    'partially_received' => PoStatus.partiallyReceived,
    'received' => PoStatus.received,
    'closed' => PoStatus.closed,
    'cancelled' => PoStatus.cancelled,
    'voided' => PoStatus.voided,
    _ => PoStatus.other,
  };

  bool get canSend => this == PoStatus.draft;
  bool get canCancel =>
      this == PoStatus.draft || this == PoStatus.sent || this == PoStatus.confirmed;
  bool get isOpen =>
      this == PoStatus.draft ||
      this == PoStatus.sent ||
      this == PoStatus.confirmed ||
      this == PoStatus.inTransit ||
      this == PoStatus.partiallyReceived;
}

/// A row of GET /purchase/orders (header only).
class PurchaseOrderModel {
  final String id;
  final String poNumber;
  final String vendorPartyId;
  String vendorName; // resolved after load
  final String sourceWarehouseId;
  final DateTime? orderDate;
  final DateTime? expectedDeliveryDate;
  final DateTime? created;
  final double totalAmount;
  final PoStatus status;
  final String rawStatus;
  final String remarks;

  PurchaseOrderModel({
    required this.id,
    required this.poNumber,
    required this.vendorPartyId,
    required this.vendorName,
    required this.sourceWarehouseId,
    required this.orderDate,
    required this.expectedDeliveryDate,
    required this.created,
    required this.totalAmount,
    required this.status,
    required this.rawStatus,
    required this.remarks,
  });

  factory PurchaseOrderModel.fromJson(Map<String, dynamic> j) =>
      PurchaseOrderModel(
        id: j['id']?.toString() ?? '',
        poNumber: j['po_number']?.toString() ?? '',
        vendorPartyId: j['vendor_party_id']?.toString() ?? '',
        vendorName: '',
        sourceWarehouseId: j['source_warehouse_id']?.toString() ?? '',
        orderDate: DateTime.tryParse(j['order_date']?.toString() ?? ''),
        expectedDeliveryDate: DateTime.tryParse(
          j['expected_delivery_date']?.toString() ?? '',
        ),
        created: DateTime.tryParse(j['created']?.toString() ?? ''),
        totalAmount: BillingCalc.toDouble(j['total_amount']),
        status: PoStatus.parse(j['status']?.toString()),
        rawStatus: j['status']?.toString() ?? '',
        remarks: j['remarks']?.toString() ?? '',
      );
}

/// A line of GET /purchase/orders/:id/documents, with its item / unit resolved.
class PurchaseOrderLineModel {
  final String itemId;
  String itemCode;
  String itemName;
  String uomName;
  final String uomGroupLineId;
  final double orderedQty;
  final double closedQty;
  final double unitPrice;
  final double gstPct;
  final double lineAmount;

  PurchaseOrderLineModel({
    required this.itemId,
    required this.itemCode,
    required this.itemName,
    required this.uomName,
    required this.uomGroupLineId,
    required this.orderedQty,
    required this.closedQty,
    required this.unitPrice,
    required this.gstPct,
    required this.lineAmount,
  });

  factory PurchaseOrderLineModel.fromJson(Map<String, dynamic> j) {
    final qty = BillingCalc.toDouble(j['ordered_quantity'] ?? j['quantity']);
    final price = BillingCalc.toDouble(j['unit_price']);
    final gst = BillingCalc.toDouble(j['gst_percentage']);
    final amount = BillingCalc.toDoubleOrNull(j['line_amount'] ?? j['line_total']);
    final disc = BillingCalc.toDouble(j['discount_amount']);
    final taxable = qty * price - disc;
    return PurchaseOrderLineModel(
      itemId: j['item_id']?.toString() ?? '',
      itemCode: '',
      itemName: '',
      uomName: '',
      uomGroupLineId: j['uom_group_line_id']?.toString() ?? '',
      orderedQty: qty,
      closedQty: BillingCalc.toDouble(j['closed_quantity']),
      unitPrice: price,
      gstPct: gst,
      lineAmount: amount ?? (taxable + taxable * gst / 100),
    );
  }
}

class PurchaseOrderDetailModel {
  final PurchaseOrderModel order;
  final List<PurchaseOrderLineModel> lines;
  final int receiptCount;
  final int invoiceCount;

  const PurchaseOrderDetailModel({
    required this.order,
    required this.lines,
    required this.receiptCount,
    required this.invoiceCount,
  });
}

/// What placing an order produced.
class PlacedPurchaseOrder {
  final String id;
  final String poNumber;
  final bool sent; // false = it is a draft on the server
  final bool savedAsDraft; // true = the user chose "Save draft" (not a failed send)
  final String message;

  const PlacedPurchaseOrder({
    required this.id,
    required this.poNumber,
    required this.sent,
    required this.message,
    this.savedAsDraft = false,
  });
}
