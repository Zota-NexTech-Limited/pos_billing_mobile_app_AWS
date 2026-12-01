import 'package:flutter/material.dart';
import 'package:pos_billing/models/common/country_code.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/models/warehouse/warehouse_model.dart';

/// Holds every controller / selected value of the party form in one place.
/// Create in initState, call [dispose] in dispose.
class PartyFormData {
  // Core information
  final fullNameController = TextEditingController();
  final phoneController = TextEditingController();
  CountryCode countryCode = CountryCode.india;
  final emailController = TextEditingController();
  String partyType = 'individual';
  DateTime? dateOfBirth;
  String? groupId;
  String? partyCategory = 'retail';
  Set<String> businessAssociations = {};
  /// "Is Vendor For" – warehouses picked via search; only their ids go to the API.
  List<WarehouseModel> vendorForWarehouses = [];
  List<String> get vendorFor => vendorForWarehouses.map((w) => w.id ?? '').where((id) => id.isNotEmpty).toList();

  // Additional information
  String? acquiredSource;
  final balanceController = TextEditingController(text: '0');
  String gstRegistrationType = 'registered';
  final panController = TextEditingController();
  String? paymentTerms;
  String? shippingMethod;
  String? sector;

  // Address (pincode first)
  final pincodeController = TextEditingController();
  final areaController = TextEditingController();
  final stateController = TextEditingController();
  final cityController = TextEditingController();
  final regionController = TextEditingController();
  final latitudeController = TextEditingController();
  final addressController = TextEditingController();
  List<String> areaSuggestions = [];

  bool get isIndividual => partyType == 'individual';
  bool get isVendor => businessAssociations.contains('Vendor');

  /// Pre-fill for Edit Party.
  void fillFrom(PartyListModel p) {
    fullNameController.text = p.displayName;
    phoneController.text = p.phonePrimary ?? '';
    emailController.text = p.email ?? '';
    partyType = (p.partyType ?? '').isEmpty ? 'individual' : p.partyType!;
    dateOfBirth = DateTime.tryParse(p.dob ?? '');
    groupId = p.partyGroupId;
    partyCategory = (p.partyCategory ?? '').isEmpty ? null : p.partyCategory;
    businessAssociations = p.businessTypes.toSet();
    // edit: API gives only ids → show them until the names are fetched
    vendorForWarehouses = (p.vendorFor ?? []).map((id) => WarehouseModel(id: id)).toList();
    acquiredSource = p.acquiredSource;
    balanceController.text = p.openingBalance ?? '0';
    gstRegistrationType = (p.gstRegistrationType ?? '').isEmpty ? 'registered' : p.gstRegistrationType!;
    panController.text = p.pan ?? '';
    shippingMethod = p.preferredShippingMethodId;
    sector = p.sector;
  }

  /// Clear everything that comes from the pincode lookup.
  void clearPincodeAddress() {
    areaController.clear();
    stateController.clear();
    cityController.clear();
    regionController.clear();
    areaSuggestions = [];
  }

  /// Request body for create / update API (keys as per list API).
  Map<String, dynamic> toJson() => {
        'first_name': fullNameController.text.trim(),
        'party_type': partyType,
        'country_code': countryCode.dialCode,
        'phone_primary': phoneController.text.trim(),
        'email': emailController.text.trim().isEmpty ? null : emailController.text.trim(),
        'dob': dateOfBirth == null
            ? null
            : '${dateOfBirth!.year}-${dateOfBirth!.month.toString().padLeft(2, '0')}-${dateOfBirth!.day.toString().padLeft(2, '0')}',
        'party_group_id': groupId,
        'party_category': partyCategory,
        'business_type': businessAssociations.isEmpty ? null : businessAssociations.join(','),
        'vendor_for': vendorFor,
        'acquired_source': acquiredSource,
        'opening_balance': balanceController.text.trim(),
        'gst_registration_type': gstRegistrationType,
        'pan': panController.text.trim().isEmpty ? null : panController.text.trim(),
        'payment_terms': paymentTerms,
        'preferred_shipping_method_id': shippingMethod,
        'sector': sector,
        'pincode': pincodeController.text.trim(),
        'area': areaController.text.trim(),
        'state': stateController.text.trim(),
        'city': cityController.text.trim(),
        'region': regionController.text.trim(),
        'latitude': latitudeController.text.trim(),
        'address': addressController.text.trim(),
      };

  /// Fields shared by create (POST) and update (PATCH).
  Map<String, dynamic> _partyBody() {
    final nameParts = fullNameController.text.trim().split(RegExp(r'\s+'));
    final balance = double.tryParse(balanceController.text.trim()) ?? 0;
    return <String, dynamic>{
      'party_type': partyType,
      'party_category': partyCategory,
      'party_group_id': groupId,
      'acquired_source': acquiredSource,
      'business_type': businessAssociations.isEmpty ? null : businessAssociations.join(','),
      'sector': sector,
      'first_name': nameParts.first,
      'last_name': nameParts.length > 1 ? nameParts.sublist(1).join(' ') : null,
      'phone_primary': phoneController.text.trim(),
      'email': emailController.text.trim(),
      'dob': isIndividual ? toJson()['dob'] : null,
      'pan': panController.text.trim(),
      'gst_registration_type': gstRegistrationType,
      'preferred_shipping_method_id': shippingMethod,
      'opening_balance': balance,
      'current_balance': balance,
      'vendor_for': vendorFor,
    };
  }

  static void _removeEmpty(Map<String, dynamic> body) =>
      body.removeWhere((key, value) => value == null || (value is String && value.isEmpty));

  /// Request body for POST /parties (create party).
  /// Empty / null values are removed so the API only gets what the user filled.
  Map<String, dynamic> toCreateJson({required String? userId}) {
    final body = _partyBody()
      ..addAll({
        'is_active': true,
        'is_inter_company': false,
        'created_by': userId,
        'updated_by': userId,
      });
    _removeEmpty(body);
    return body;
  }

  /// Request body for PATCH /parties/{id} (edit party).
  /// Same as create, plus party_code / store_id / status from [base].
  /// A field the user CLEARED (had a value before, empty now) is sent as null
  /// so the backend clears it too.
  Map<String, dynamic> toUpdateJson({required PartyListModel base, required String? userId}) {
    final body = _partyBody()
      ..addAll({
        'party_code': base.partyCode,
        'is_active': base.isActive ?? true,
        'is_inter_company': base.isInterCompany ?? false,
        'store_id': base.storeId,
        'updated_by': userId,
      });

    final cleared = <String>[
      if ((base.email ?? '').isNotEmpty && emailController.text.trim().isEmpty) 'email',
      if ((base.pan ?? '').isNotEmpty && panController.text.trim().isEmpty) 'pan',
      if ((base.lastName ?? '').isNotEmpty && body['last_name'] == null) 'last_name',
      if ((base.dob ?? '').isNotEmpty && body['dob'] == null) 'dob',
      if ((base.partyCategory ?? '').isNotEmpty && partyCategory == null) 'party_category',
      if ((base.partyGroupId ?? '').isNotEmpty && groupId == null) 'party_group_id',
      if ((base.acquiredSource ?? '').isNotEmpty && acquiredSource == null) 'acquired_source',
      if ((base.businessType ?? '').isNotEmpty && businessAssociations.isEmpty) 'business_type',
      if ((base.sector ?? '').isNotEmpty && sector == null) 'sector',
      if ((base.preferredShippingMethodId ?? '').isNotEmpty && shippingMethod == null) 'preferred_shipping_method_id',
    ];

    _removeEmpty(body);
    for (final key in cleared) {
      body[key] = null;
    }
    return body;
  }

  /// Text snapshot of all values – compare two snapshots to detect unsaved changes.
  String snapshot() => toJson().toString();

  /// Party model built from the form (used to show Party Details after save).
  /// TODO: replace with the party returned by the create / update API.
  PartyListModel toPartyModel({PartyListModel? base}) => PartyListModel(
        id: base?.id ?? '',
        partyCode: (base?.partyCode ?? '').isEmpty ? 'New party' : base!.partyCode,
        created: base?.created ?? DateTime.now(),
        updated: DateTime.now(),
        firstName: fullNameController.text.trim(),
        partyType: partyType,
        partyCategory: partyCategory,
        partyGroupId: groupId,
        phonePrimary: phoneController.text.trim(),
        email: emailController.text.trim(),
        dob: toJson()['dob'],
        businessType: businessAssociations.join(','),
        vendorFor: vendorFor,
        acquiredSource: acquiredSource,
        sector: sector,
        pan: panController.text.trim(),
        gstin: base?.gstin,
        gstRegistrationType: gstRegistrationType,
        openingBalance: balanceController.text.trim(),
        currentBalance: base?.currentBalance ?? balanceController.text.trim(),
        preferredShippingMethodId: shippingMethod,
        isActive: base?.isActive ?? true,
        storeId: base?.storeId,
      );

  void dispose() {
    for (final c in [
      fullNameController,
      phoneController,
      emailController,
      balanceController,
      panController,
      pincodeController,
      areaController,
      stateController,
      cityController,
      regionController,
      latitudeController,
      addressController,
    ]) {
      c.dispose();
    }
  }
}
