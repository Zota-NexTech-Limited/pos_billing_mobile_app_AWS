import 'package:flutter/material.dart';
import 'package:pos_billing/models/common/country_code.dart';
import 'package:pos_billing/models/party/party_list_model.dart';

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
  String? partyCategory;
  Set<String> businessAssociations = {};
  Set<String> vendorFor = {};

  // Additional information
  String? acquiredSource;
  final balanceController = TextEditingController(text: '0.00');
  String gstRegistrationType = 'unregistered';
  final panController = TextEditingController();
  final gstController = TextEditingController();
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
  bool get isGstRegistered => gstRegistrationType != 'unregistered';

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
    vendorFor = (p.vendorFor ?? []).toSet();
    acquiredSource = p.acquiredSource;
    balanceController.text = p.openingBalance ?? '0.00';
    gstRegistrationType = p.gstRegistrationType ?? 'unregistered';
    panController.text = p.pan ?? '';
    gstController.text = p.gstin ?? '';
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
        'vendor_for': vendorFor.toList(),
        'acquired_source': acquiredSource,
        'opening_balance': balanceController.text.trim(),
        'gst_registration_type': gstRegistrationType,
        'pan': panController.text.trim().isEmpty ? null : panController.text.trim(),
        'gstin': gstController.text.trim().isEmpty ? null : gstController.text.trim(),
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
        vendorFor: vendorFor.toList(),
        acquiredSource: acquiredSource,
        sector: sector,
        pan: panController.text.trim(),
        gstin: gstController.text.trim(),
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
      gstController,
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
