// To parse this JSON data, do
//
//     final warehouseModel = warehouseModelFromJson(jsonString);

import 'dart:convert';

WarehouseModel warehouseModelFromJson(String str) => WarehouseModel.fromJson(json.decode(str));

String warehouseModelToJson(WarehouseModel data) => json.encode(data.toJson());

class WarehouseModel {
  String? id;
  DateTime? created;
  DateTime? updated;
  String? warehouseCode;
  String? warehouseName;
  String? warehouseType;
  String? storeType;
  String? ownerPartyId;
  String? address;
  String? city;
  String? area;
  String? district;
  String? state;
  String? region;
  String? country;
  String? pincode;
  String? phonePrimary;
  String? phoneSecondary;
  String? taxCode;
  String? pan;
  bool? isActive;

  WarehouseModel({
    this.id,
    this.created,
    this.updated,
    this.warehouseCode,
    this.warehouseName,
    this.warehouseType,
    this.storeType,
    this.ownerPartyId,
    this.address,
    this.city,
    this.area,
    this.district,
    this.state,
    this.region,
    this.country,
    this.pincode,
    this.phonePrimary,
    this.phoneSecondary,
    this.taxCode,
    this.pan,
    this.isActive,
  });

  factory WarehouseModel.fromJson(Map<String, dynamic> json) => WarehouseModel(
        id: json["id"] == null ? "" : json["id"].toString(),
        created: json["created"] == null ? null : DateTime.tryParse(json["created"].toString()),
        updated: json["updated"] == null ? null : DateTime.tryParse(json["updated"].toString()),
        warehouseCode: json["warehouse_code"] == null ? "" : json["warehouse_code"].toString(),
        warehouseName: json["warehouse_name"] == null ? "" : json["warehouse_name"].toString(),
        warehouseType: json["warehouse_type"]?.toString(),
        storeType: json["store_type"]?.toString(),
        ownerPartyId: json["owner_party_id"]?.toString(),
        address: json["address"]?.toString(),
        city: json["city"]?.toString(),
        area: json["area"]?.toString(),
        district: json["district"]?.toString(),
        state: json["state"]?.toString(),
        region: json["region"]?.toString(),
        country: json["country"]?.toString(),
        pincode: json["pincode"]?.toString(),
        phonePrimary: json["phone_primary"]?.toString(),
        phoneSecondary: json["phone_secondary"]?.toString(),
        taxCode: json["tax_code"]?.toString(),
        pan: json["pan"]?.toString(),
        isActive: json["is_active"] ?? true,
      );

  Map<String, dynamic> toJson() => {
        "id": id,
        "created": created?.toIso8601String(),
        "updated": updated?.toIso8601String(),
        "warehouse_code": warehouseCode,
        "warehouse_name": warehouseName,
        "warehouse_type": warehouseType,
        "store_type": storeType,
        "owner_party_id": ownerPartyId,
        "address": address,
        "city": city,
        "area": area,
        "district": district,
        "state": state,
        "region": region,
        "country": country,
        "pincode": pincode,
        "phone_primary": phonePrimary,
        "phone_secondary": phoneSecondary,
        "tax_code": taxCode,
        "pan": pan,
        "is_active": isActive,
      };

  ///****************************************************
  /// UI helpers

  /// "HGJSUR0222" – falls back to a short id when only the id is known (edit mode).
  String get displayCode {
    if ((warehouseCode ?? '').isNotEmpty) return warehouseCode!;
    final i = id ?? '';
    return i.length > 8 ? '${i.substring(0, 8).toUpperCase()}…' : i;
  }

  /// "SURAT, GUJARAT"
  String get location => [city, state].where((e) => (e ?? '').isNotEmpty).join(', ');
}
