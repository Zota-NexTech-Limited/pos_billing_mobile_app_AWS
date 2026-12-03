import 'package:pos_billing/helper/billing_calc.dart';

/// Row of GET /items/search (and GET /items/:id).
class ItemSearchModel {
  final String id;
  final String itemCode;
  final String itemName;
  final String genericName;
  final String hsnCode;
  final String baseUomId;
  final String uomGroupId;
  final String uomName;
  final double unitPrice;
  final String manufacturerId;
  final String mfgBy;
  final String schedule;

  const ItemSearchModel({
    required this.id,
    required this.itemCode,
    required this.itemName,
    required this.genericName,
    required this.hsnCode,
    required this.baseUomId,
    required this.uomGroupId,
    required this.uomName,
    required this.unitPrice,
    required this.manufacturerId,
    required this.mfgBy,
    required this.schedule,
  });

  factory ItemSearchModel.fromJson(Map<String, dynamic> json) =>
      ItemSearchModel(
        id: json['id']?.toString() ?? '',
        itemCode: json['item_code']?.toString() ?? '',
        itemName: json['item_name']?.toString() ?? '',
        genericName: json['item_generic_name']?.toString() ?? '',
        hsnCode: json['hsn_code']?.toString() ?? '',
        baseUomId: json['base_uom_id']?.toString() ?? '',
        uomGroupId:
            (json['uom_group_id'] ?? json['uom_group'])?.toString() ?? '',
        uomName: json['uom_name']?.toString() ?? '',
        unitPrice: BillingCalc.toDouble(json['unit_price']),
        manufacturerId:
            (json['manufacturer_id'] ?? json['manufacturer'])?.toString() ?? '',
        mfgBy: json['mfg_by']?.toString() ?? '',
        schedule: (json['schedule'] ?? json['sch'])?.toString() ?? '',
      );

  String get displayName => itemName.isNotEmpty ? itemName : itemCode;
}

/// Row of GET /inventory/transfers/items/:id/batches – batches with stock on hand.
class BatchOptionModel {
  final String id;
  final String batchNumber;
  final DateTime? expiryDate;
  final double mrp;

  const BatchOptionModel({
    required this.id,
    required this.batchNumber,
    required this.expiryDate,
    required this.mrp,
  });

  factory BatchOptionModel.fromJson(Map<String, dynamic> json) =>
      BatchOptionModel(
        id: json['id']?.toString() ?? '',
        batchNumber: json['batch_number']?.toString() ?? '',
        expiryDate: DateTime.tryParse(json['expiry_date']?.toString() ?? ''),
        mrp: BillingCalc.toDouble(json['mrp']),
      );

  bool get isExpired =>
      expiryDate != null && expiryDate!.isBefore(DateTime.now());
}

/// One entry of POST /inventory/batch-selection `data.items[0].allocations` (FEFO pick).
/// `allocatedQuantityInUom` is in the requested uom – the one to compare with the typed qty.
class BatchAllocationModel {
  final String batchId;
  final String locationId;
  final DateTime? expiryDate;
  final double quantity;
  final double reservedQuantity;
  final double allocatedQuantity;
  final double allocatedQuantityInUom;

  const BatchAllocationModel({
    required this.batchId,
    required this.locationId,
    required this.expiryDate,
    required this.quantity,
    required this.reservedQuantity,
    required this.allocatedQuantity,
    required this.allocatedQuantityInUom,
  });

  factory BatchAllocationModel.fromJson(Map<String, dynamic> json) =>
      BatchAllocationModel(
        batchId: json['batch_id']?.toString() ?? '',
        locationId: json['location_id']?.toString() ?? '',
        expiryDate: DateTime.tryParse(json['expiry_date']?.toString() ?? ''),
        quantity: BillingCalc.toDouble(json['quantity']),
        reservedQuantity: BillingCalc.toDouble(json['reserved_quantity']),
        allocatedQuantity: BillingCalc.toDouble(json['allocated_quantity']),
        allocatedQuantityInUom: BillingCalc.toDouble(
          json['allocated_quantity_in_uom'] ?? json['allocated_quantity'],
        ),
      );

  double get available =>
      (quantity - reservedQuantity) < 0 ? 0.0 : quantity - reservedQuantity;
}

/// Row of GET /inventory/quants – stock of one batch in one location.
class StockQuantModel {
  final String batchId;
  final String locationId;
  final double quantity;
  final double reservedQuantity;

  const StockQuantModel({
    required this.batchId,
    required this.locationId,
    required this.quantity,
    required this.reservedQuantity,
  });

  factory StockQuantModel.fromJson(Map<String, dynamic> json) =>
      StockQuantModel(
        batchId: json['batch_id']?.toString() ?? '',
        locationId: json['location_id']?.toString() ?? '',
        quantity: BillingCalc.toDouble(json['quantity']),
        reservedQuantity: BillingCalc.toDouble(json['reserved_quantity']),
      );

  double get available =>
      (quantity - reservedQuantity) < 0 ? 0.0 : quantity - reservedQuantity;
}

class DoctorModel {
  final String id;
  final String name;
  final String phone;

  const DoctorModel({required this.id, required this.name, this.phone = ''});

  factory DoctorModel.fromJson(Map<String, dynamic> json) => DoctorModel(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    phone: json['phone']?.toString() ?? '',
  );
}

/// Batch details from GET /inventory/batches/:id.
class BatchInfoModel {
  final String batchNumber;
  final DateTime? expiryDate;
  final double mrp;

  const BatchInfoModel({
    required this.batchNumber,
    required this.expiryDate,
    required this.mrp,
  });
}

/// A unit inside an item's UOM group. Sale lines are keyed by this line id, not the uom id.
class UomGroupLineModel {
  final String id;
  final String uomId;

  const UomGroupLineModel({required this.id, required this.uomId});
}

/// Molecule of an item (GET /items/:id/compositions).
class CompositionModel {
  final String moleculeName;
  final String moleculeCode;
  final String strength;
  final String unit;

  const CompositionModel({
    required this.moleculeName,
    required this.moleculeCode,
    required this.strength,
    required this.unit,
  });

  factory CompositionModel.fromJson(Map<String, dynamic> json) =>
      CompositionModel(
        moleculeName: json['molecule_name']?.toString() ?? '',
        moleculeCode: json['molecule_code']?.toString() ?? '',
        strength: json['strength']?.toString() ?? '',
        unit: json['unit']?.toString() ?? '',
      );

  String get display => [
    moleculeName,
    if (strength.isNotEmpty) '$strength${unit.isEmpty ? '' : ' $unit'}',
  ].join(' ');
}

/// Alternative item + its live stock (GET /items/:id/alternatives).
class AlternativeItemModel {
  final ItemSearchModel item;
  final double? availQty;

  const AlternativeItemModel({required this.item, required this.availQty});
}

/// Customer address (GET /parties/:id/addresses).
class PartyAddressModel {
  final String id;
  final String addressType; // billing | shipping
  final String label;
  final String addressLine;
  final String area;
  final String landmark;
  final String townOrVillage;
  final String pincode;
  final String gstin;
  final String pan;
  final bool isDefault;

  const PartyAddressModel({
    required this.id,
    required this.addressType,
    required this.label,
    required this.addressLine,
    required this.area,
    required this.landmark,
    required this.townOrVillage,
    required this.pincode,
    required this.gstin,
    required this.pan,
    required this.isDefault,
  });

  factory PartyAddressModel.fromJson(Map<String, dynamic> json) =>
      PartyAddressModel(
        id: json['id']?.toString() ?? '',
        addressType: json['address_type']?.toString() ?? 'billing',
        label: json['label']?.toString() ?? '',
        addressLine: json['address_line']?.toString() ?? '',
        area: json['area']?.toString() ?? '',
        landmark: json['landmark']?.toString() ?? '',
        townOrVillage: json['town_or_village']?.toString() ?? '',
        pincode: json['pincode']?.toString() ?? '',
        gstin: json['gstin']?.toString() ?? '',
        pan: json['pan']?.toString() ?? '',
        isDefault: json['is_default'] == true,
      );

  bool get isBilling => addressType.toLowerCase() == 'billing';

  String get typeLabel => isBilling ? 'Billing' : 'Shipping';

  /// "12 MG Road, Indiranagar, Near Metro, Bengaluru – 560038"
  String get fullAddress {
    final parts = [
      addressLine,
      area,
      landmark,
      townOrVillage,
    ].where((p) => p.trim().isNotEmpty).join(', ');
    return pincode.isEmpty ? parts : '$parts – $pincode';
  }
}
