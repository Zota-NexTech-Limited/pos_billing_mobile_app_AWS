// To parse this JSON data, do
//
//     final partyListModel = partyListModelFromJson(jsonString);

import 'dart:convert';

List<PartyListModel> partyListModelFromJson(String str) =>
    List<PartyListModel>.from(json.decode(str).map((x) => PartyListModel.fromJson(x)));

String partyListModelToJson(List<PartyListModel> data) =>
    json.encode(List<dynamic>.from(data.map((x) => x.toJson())));

class PartyListModel {
  String? id;
  DateTime? created;
  DateTime? updated;
  String? partyCode;
  String? partyType;
  String? partyCategory;
  String? partyGroupId;
  List<String>? vendorFor;
  String? acquiredSource;
  String? businessType;
  String? sector;
  String? firstName;
  String? lastName;
  String? companyName;
  String? phonePrimary;
  String? phoneSecondary;
  String? email;
  String? dob;
  String? gender;
  String? pan;
  String? gstin;
  String? gstRegistrationType;
  String? gstinCertificateUrl;
  String? dlNo;
  String? dlCertificateUrl;
  String? fssaiNo;
  String? fssaiCertificateUrl;
  String? priceListId;
  String? preferredShippingMethodId;
  String? openingBalance;
  String? currentBalance;
  bool? isActive;
  DateTime? activeFrom;
  DateTime? inactiveFrom;
  String? remarks;
  bool? isInterCompany;
  String? storeId;
  String? createdBy;
  String? updatedBy;

  PartyListModel({
    this.id,
    this.created,
    this.updated,
    this.partyCode,
    this.partyType,
    this.partyCategory,
    this.partyGroupId,
    this.vendorFor,
    this.acquiredSource,
    this.businessType,
    this.sector,
    this.firstName,
    this.lastName,
    this.companyName,
    this.phonePrimary,
    this.phoneSecondary,
    this.email,
    this.dob,
    this.gender,
    this.pan,
    this.gstin,
    this.gstRegistrationType,
    this.gstinCertificateUrl,
    this.dlNo,
    this.dlCertificateUrl,
    this.fssaiNo,
    this.fssaiCertificateUrl,
    this.priceListId,
    this.preferredShippingMethodId,
    this.openingBalance,
    this.currentBalance,
    this.isActive,
    this.activeFrom,
    this.inactiveFrom,
    this.remarks,
    this.isInterCompany,
    this.storeId,
    this.createdBy,
    this.updatedBy,
  });

  factory PartyListModel.fromJson(Map<String, dynamic> json) => PartyListModel(
        id: json["id"] == null ? "" : json["id"].toString(),
        created: json["created"] == null ? null : DateTime.tryParse(json["created"].toString())?.toLocal(),
        updated: json["updated"] == null ? null : DateTime.tryParse(json["updated"].toString())?.toLocal(),
        partyCode: json["party_code"] == null ? "" : json["party_code"].toString(),
        partyType: json["party_type"] == null ? "" : json["party_type"].toString(),
        partyCategory: json["party_category"] == null ? "" : json["party_category"].toString(),
        partyGroupId: json["party_group_id"]?.toString(),
        vendorFor: json["vendor_for"] == null
            ? []
            : List<String>.from(json["vendor_for"].map((x) => x.toString())),
        acquiredSource: json["acquired_source"]?.toString(),
        businessType: json["business_type"] == null ? "" : json["business_type"].toString(),
        sector: json["sector"]?.toString(),
        firstName: json["first_name"] == null ? "" : json["first_name"].toString(),
        lastName: json["last_name"] == null ? "" : json["last_name"].toString(),
        companyName: json["company_name"] == null ? "" : json["company_name"].toString(),
        phonePrimary: json["phone_primary"] == null ? "" : json["phone_primary"].toString(),
        phoneSecondary: json["phone_secondary"]?.toString(),
        email: json["email"]?.toString(),
        dob: json["dob"]?.toString(),
        gender: json["gender"]?.toString(),
        pan: json["pan"]?.toString(),
        gstin: json["gstin"]?.toString(),
        gstRegistrationType: json["gst_registration_type"]?.toString(),
        gstinCertificateUrl: json["gstin_certificate_url"]?.toString(),
        dlNo: json["dl_no"]?.toString(),
        dlCertificateUrl: json["dl_certificate_url"]?.toString(),
        fssaiNo: json["fssai_no"]?.toString(),
        fssaiCertificateUrl: json["fssai_certificate_url"]?.toString(),
        priceListId: json["price_list_id"]?.toString(),
        preferredShippingMethodId: json["preferred_shipping_method_id"]?.toString(),
        openingBalance: json["opening_balance"] == null ? "0.00" : json["opening_balance"].toString(),
        currentBalance: json["current_balance"] == null ? "0.00" : json["current_balance"].toString(),
        isActive: json["is_active"] ?? false,
        activeFrom: json["active_from"] == null ? null : DateTime.tryParse(json["active_from"].toString()),
        inactiveFrom: json["inactive_from"] == null ? null : DateTime.tryParse(json["inactive_from"].toString()),
        remarks: json["remarks"]?.toString(),
        isInterCompany: json["is_inter_company"] ?? false,
        storeId: json["store_id"] == null ? "" : json["store_id"].toString(),
        createdBy: json["created_by"]?.toString(),
        updatedBy: json["updated_by"]?.toString(),
      );

  Map<String, dynamic> toJson() => {
        "id": id,
        "created": created?.toUtc().toIso8601String(),
        "updated": updated?.toUtc().toIso8601String(),
        "party_code": partyCode,
        "party_type": partyType,
        "party_category": partyCategory,
        "party_group_id": partyGroupId,
        "vendor_for": vendorFor == null ? [] : List<dynamic>.from(vendorFor!.map((x) => x)),
        "acquired_source": acquiredSource,
        "business_type": businessType,
        "sector": sector,
        "first_name": firstName,
        "last_name": lastName,
        "company_name": companyName,
        "phone_primary": phonePrimary,
        "phone_secondary": phoneSecondary,
        "email": email,
        "dob": dob,
        "gender": gender,
        "pan": pan,
        "gstin": gstin,
        "gst_registration_type": gstRegistrationType,
        "gstin_certificate_url": gstinCertificateUrl,
        "dl_no": dlNo,
        "dl_certificate_url": dlCertificateUrl,
        "fssai_no": fssaiNo,
        "fssai_certificate_url": fssaiCertificateUrl,
        "price_list_id": priceListId,
        "preferred_shipping_method_id": preferredShippingMethodId,
        "opening_balance": openingBalance,
        "current_balance": currentBalance,
        "is_active": isActive,
        "active_from": activeFrom == null
            ? null
            : "${activeFrom!.year.toString().padLeft(4, '0')}-${activeFrom!.month.toString().padLeft(2, '0')}-${activeFrom!.day.toString().padLeft(2, '0')}",
        "inactive_from": inactiveFrom == null
            ? null
            : "${inactiveFrom!.year.toString().padLeft(4, '0')}-${inactiveFrom!.month.toString().padLeft(2, '0')}-${inactiveFrom!.day.toString().padLeft(2, '0')}",
        "remarks": remarks,
        "is_inter_company": isInterCompany,
        "store_id": storeId,
        "created_by": createdBy,
        "updated_by": updatedBy,
      };

  ///****************************************************
  /// UI helpers

  /// Company name for businesses, otherwise "first last".
  String get displayName {
    if ((companyName ?? "").trim().isNotEmpty) return companyName!.trim();
    final name = [firstName, lastName].where((e) => (e ?? "").trim().isNotEmpty).join(" ");
    return name.isEmpty ? (partyCode ?? "") : name;
  }

  String get initials {
    final words = displayName.trim().split(RegExp(r"\s+")).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return "?";
    if (words.length == 1) return words.first[0].toUpperCase();
    return (words[0][0] + words[1][0]).toUpperCase();
  }

  String get partyTypeLabel => _capitalize(partyType);

  String get partyCategoryLabel => _capitalize(partyCategory);

  /// "Vendor,Inter Company Vendor,Store" -> ["Vendor", "Inter Company Vendor", "Store"]
  List<String> get businessTypes =>
      (businessType ?? "").split(",").map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  /// active_from is not sent for every record, so fall back to created date.
  DateTime? get activeFromDate => activeFrom ?? created;

  DateTime? get lastActivityDate => updated ?? created;

  static String _capitalize(String? v) {
    if (v == null || v.isEmpty) return "";
    return v[0].toUpperCase() + v.substring(1);
  }
}
