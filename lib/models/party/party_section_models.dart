// Party sections (each has its own API under /parties/:id/...). Every model reads the API row
// and builds the payload the web Create Party page sends ("" → left out).

String _s(dynamic v) => v == null ? '' : v.toString();

bool _b(dynamic v) => v == true || v == 'true';

/// Adds key: value only when value is a non-empty string.
void _put(Map<String, dynamic> m, String key, String value) {
  final v = value.trim();
  if (v.isNotEmpty) m[key] = v;
}

DateTime? _date(String v) => v.isEmpty ? null : DateTime.tryParse(v);

String apiDate(DateTime? d) => d == null
    ? ''
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

///****************************************************
/// Contact person – /parties/:id/contact-persons
/// Its address is a party_address row (address_type 'contact') referenced by address_id.
class ContactPersonModel {
  String id;
  String addressId;
  String name;
  String designation;
  String phone;
  String email;
  bool isDefault;
  // address (from the linked party_address)
  String pincode;
  String address;
  String city;
  String district;
  String state;
  String country;

  ContactPersonModel({
    this.id = '',
    this.addressId = '',
    this.name = '',
    this.designation = '',
    this.phone = '',
    this.email = '',
    this.isDefault = false,
    this.pincode = '',
    this.address = '',
    this.city = '',
    this.district = '',
    this.state = '',
    this.country = '',
  });

  factory ContactPersonModel.fromJson(
    Map<String, dynamic> j,
    Map<String, PartyAddressFullModel> addressById,
  ) {
    final a = addressById[_s(j['address_id'])];
    return ContactPersonModel(
      id: _s(j['id']),
      addressId: a?.id ?? '',
      name: _s(j['name']),
      designation: _s(j['designation']),
      phone: _s(j['phone'])
          .replaceAll(RegExp(r'\D'), '')
          .replaceFirst(RegExp(r'^91(?=\d{10}$)'), ''),
      email: _s(j['email']),
      isDefault: _b(j['is_default']),
      pincode: a?.pincode ?? '',
      address: a?.street ?? '',
      city: a?.city ?? '',
      district: a?.district ?? '',
      state: a?.state ?? '',
      country: a?.country ?? '',
    );
  }

  bool get hasAddress => pincode.isNotEmpty || address.trim().isNotEmpty;

  String get addressLine => [
    address,
    city,
    district,
    state,
    pincode,
  ].where((e) => e.trim().isNotEmpty).join(', ');

  Map<String, dynamic> addressPayload() => {
    'address_type': 'contact',
    'address_line': address.trim().isEmpty ? null : address.trim(),
    'pincode': pincode.isEmpty ? null : pincode,
    'district': district.isEmpty ? null : district,
    'city': city.isEmpty ? null : city,
    'state': state.isEmpty ? null : state,
    'country': country.isEmpty ? null : country,
  };

  Map<String, dynamic> toPayload({String? addressId}) {
    final m = <String, dynamic>{'name': name.trim(), 'is_default': isDefault};
    _put(m, 'designation', designation);
    _put(m, 'phone', phone);
    _put(m, 'email', email);
    if (addressId != null && addressId.isNotEmpty) m['address_id'] = addressId;
    return m;
  }
}

///****************************************************
/// Bank account – /parties/:id/bank-details
class BankAccountModel {
  String id;
  String bankName;
  String accountNumber;
  String branch;
  String ifscCode;
  bool isDefault;

  BankAccountModel({
    this.id = '',
    this.bankName = '',
    this.accountNumber = '',
    this.branch = '',
    this.ifscCode = '',
    this.isDefault = false,
  });

  factory BankAccountModel.fromJson(Map<String, dynamic> j) => BankAccountModel(
    id: _s(j['id']),
    bankName: _s(j['bank_name']),
    accountNumber: _s(j['account_no']),
    branch: _s(j['branch']),
    ifscCode: _s(j['ifsc_code']).toUpperCase(),
    isDefault: _b(j['is_default']),
  );

  /// •••• 1234
  String get maskedAccount => accountNumber.length <= 4
      ? accountNumber
      : '•••• ${accountNumber.substring(accountNumber.length - 4)}';

  Map<String, dynamic> toPayload() {
    final m = <String, dynamic>{'is_default': isDefault};
    _put(m, 'bank_name', bankName);
    _put(m, 'branch', branch);
    _put(m, 'account_no', accountNumber);
    _put(m, 'ifsc_code', ifscCode);
    return m;
  }
}

///****************************************************
/// Payment term – PUT /parties/:id/payment-term (one per party)
class PaymentTermModel {
  String paymentTerm;
  String creditLimit;
  String commitmentLimit;
  String totalDiscountPct;
  String discountGroupId;
  String priceListId;

  PaymentTermModel({
    this.paymentTerm = '',
    this.creditLimit = '',
    this.commitmentLimit = '',
    this.totalDiscountPct = '',
    this.discountGroupId = '',
    this.priceListId = '',
  });

  factory PaymentTermModel.fromJson(Map<String, dynamic> j) => PaymentTermModel(
    paymentTerm: _s(j['payment_term']),
    creditLimit: _s(j['credit_limit']),
    commitmentLimit: _s(j['commitment_limit']),
    totalDiscountPct: _s(j['total_discount_pct']),
    discountGroupId: _s(j['discount_group_id']),
    priceListId: _s(j['price_list_id']),
  );

  bool get isFilled => [
    paymentTerm,
    creditLimit,
    commitmentLimit,
    totalDiscountPct,
    discountGroupId,
    priceListId,
  ].any((e) => e.isNotEmpty);

  /// discount_group_id / price_list_id are only sent when they are real ids (same as web).
  Map<String, dynamic> toPayload() {
    final uuid = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
      caseSensitive: false,
    );
    final m = <String, dynamic>{};
    _put(m, 'payment_term', paymentTerm);
    _put(m, 'credit_limit', creditLimit);
    _put(m, 'commitment_limit', commitmentLimit);
    _put(m, 'total_discount_pct', totalDiscountPct);
    if (uuid.hasMatch(discountGroupId))
      m['discount_group_id'] = discountGroupId;
    if (uuid.hasMatch(priceListId)) m['price_list_id'] = priceListId;
    return m;
  }
}

///****************************************************
/// Accounting – /parties/:id/accounting (read only on mobile, same as web)
class AccountingModel {
  final String connectedPartyId;
  final bool paymentConsolidation;
  final bool deliveryConsolidation;

  const AccountingModel({
    this.connectedPartyId = '',
    this.paymentConsolidation = false,
    this.deliveryConsolidation = false,
  });

  factory AccountingModel.fromJson(Map<String, dynamic> j) => AccountingModel(
    connectedPartyId: _s(j['connected_party_id']),
    paymentConsolidation: _b(j['payment_consolidation']),
    deliveryConsolidation: _b(j['delivery_consolidation']),
  );

  bool get isFilled =>
      connectedPartyId.isNotEmpty ||
      paymentConsolidation ||
      deliveryConsolidation;
}

///****************************************************
/// Address – /parties/:id/addresses (billing = "Pay To", shipping = "Ship To")
class PartyAddressFullModel {
  String id;
  String addressType;
  String label; // company / label
  String street;
  String area;
  String landmark;
  String townOrVillage;
  String city;
  String district;
  String state;
  String country;
  String pincode;
  String gstin;
  String pan;
  String fssaiNo;
  String dl20b;
  String dl21b;
  String dl21c;
  String dl21f;
  bool isDefault;

  PartyAddressFullModel({
    this.id = '',
    this.addressType = 'billing',
    this.label = '',
    this.street = '',
    this.area = '',
    this.landmark = '',
    this.townOrVillage = '',
    this.city = '',
    this.district = '',
    this.state = '',
    this.country = '',
    this.pincode = '',
    this.gstin = '',
    this.pan = '',
    this.fssaiNo = '',
    this.dl20b = '',
    this.dl21b = '',
    this.dl21c = '',
    this.dl21f = '',
    this.isDefault = false,
  });

  /// Legacy rows may hold a raw id in city/district/state/country – never show those.
  static String _name(dynamic name, dynamic legacyId) {
    final n = _s(name);
    if (n.isNotEmpty) return n;
    final id = _s(legacyId);
    return RegExp(r'^[0-9a-f-]{36}$', caseSensitive: false).hasMatch(id)
        ? ''
        : id;
  }

  factory PartyAddressFullModel.fromJson(Map<String, dynamic> j) =>
      PartyAddressFullModel(
        id: _s(j['id']),
        addressType: _s(j['address_type']).isEmpty
            ? 'billing'
            : _s(j['address_type']),
        label: _s(j['label']),
        street: _s(j['address_line']),
        area: _s(j['area']),
        landmark: _s(j['landmark']),
        townOrVillage: _s(j['town_or_village']),
        city: _name(j['city'], j['city_id']),
        district: _name(j['district'], j['district_id']),
        state: _name(j['state'], j['state_id']),
        country: _name(j['country'], j['country_id']),
        pincode: _s(j['pincode']),
        gstin: _s(j['gstin']),
        pan: _s(j['pan']),
        fssaiNo: _s(j['fssai_no']),
        dl20b: _s(j['dl_no_20_20b']),
        dl21b: _s(j['dl_no_21_21b']),
        dl21c: _s(j['dl_no_21c']),
        dl21f: _s(j['dl_no_21f']),
        isDefault: _b(j['is_default']),
      );

  bool get isBilling => addressType == 'billing';

  String get typeLabel => isBilling ? 'Pay To (Billing)' : 'Ship To (Shipping)';

  String get fullAddress {
    final parts = [
      street,
      area,
      landmark,
      townOrVillage,
      city,
      district,
      state,
    ].where((p) => p.trim().isNotEmpty).join(', ');
    return pincode.isEmpty ? parts : '$parts – $pincode';
  }

  /// Same place = same street/area/landmark/town/city/district/state/country/pincode.
  String get placeKey =>
      [
            street,
            area,
            landmark,
            townOrVillage,
            city,
            district,
            state,
            country,
            pincode,
          ]
          .map((v) => v.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' '))
          .join('|');

  Map<String, dynamic> toPayload() {
    final m = <String, dynamic>{
      'address_type': addressType,
      'is_default': isDefault,
    };
    _put(m, 'label', label);
    _put(m, 'address_line', street);
    _put(m, 'area', area);
    _put(m, 'landmark', landmark);
    _put(m, 'town_or_village', townOrVillage);
    _put(m, 'city', city);
    _put(m, 'district', district);
    _put(m, 'state', state);
    _put(m, 'country', country);
    _put(m, 'pincode', pincode);
    _put(m, 'gstin', gstin);
    _put(m, 'pan', pan);
    _put(m, 'dl_no_20_20b', dl20b);
    _put(m, 'dl_no_21_21b', dl21b);
    _put(m, 'dl_no_21c', dl21c);
    _put(m, 'dl_no_21f', dl21f);
    _put(m, 'fssai_no', fssaiNo);
    return m;
  }
}

///****************************************************
/// Patient info – /parties/:id/patient-info (one per party)
class PatientInfoModel {
  String id;
  String patientName;
  String gender;
  String abhaNumber;
  String bloodGroup;
  String dob; // yyyy-MM-dd
  String weight;
  String height;
  String primaryDoctor;
  String idProofType;
  String idProofNumber;
  String medicalHistory;
  String allergies;
  String currentMedications;
  String emergencyContact;
  String emergencyContactNumber;

  PatientInfoModel({
    this.id = '',
    this.patientName = '',
    this.gender = '',
    this.abhaNumber = '',
    this.bloodGroup = '',
    this.dob = '',
    this.weight = '',
    this.height = '',
    this.primaryDoctor = '',
    this.idProofType = '',
    this.idProofNumber = '',
    this.medicalHistory = '',
    this.allergies = '',
    this.currentMedications = '',
    this.emergencyContact = '',
    this.emergencyContactNumber = '',
  });

  factory PatientInfoModel.fromJson(Map<String, dynamic> j) => PatientInfoModel(
    id: _s(j['id']),
    patientName: _s(j['patient_name']),
    gender: _s(j['gender']),
    abhaNumber: _s(j['abha_number']),
    bloodGroup: _s(j['blood_group']),
    dob: _s(j['dob']).length >= 10
        ? _s(j['dob']).substring(0, 10)
        : _s(j['dob']),
    weight: _s(j['weight']),
    height: _s(j['height']),
    primaryDoctor: _s(j['primary_doctor']),
    idProofType: _s(j['id_proof_type']),
    idProofNumber: _s(j['id_proof_number']),
    medicalHistory: _s(j['medical_history']),
    allergies: _s(j['allergies']),
    currentMedications: _s(j['current_medications']),
    emergencyContact: _s(j['emergency_contact']),
    emergencyContactNumber: _s(
      j['emergency_contact_number'],
    ).replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^91(?=\d{10}$)'), ''),
  );

  DateTime? get dobDate => _date(dob);

  Map<String, dynamic> toPayload() {
    final m = <String, dynamic>{};
    _put(m, 'patient_name', patientName);
    _put(m, 'gender', gender);
    _put(m, 'abha_number', abhaNumber);
    _put(m, 'blood_group', bloodGroup);
    _put(m, 'dob', dob);
    _put(m, 'weight', weight);
    _put(m, 'height', height);
    _put(m, 'primary_doctor', primaryDoctor);
    _put(m, 'id_proof_type', idProofType);
    _put(m, 'id_proof_number', idProofNumber);
    _put(m, 'medical_history', medicalHistory);
    _put(m, 'allergies', allergies);
    _put(m, 'current_medications', currentMedications);
    _put(m, 'emergency_contact', emergencyContact);
    _put(m, 'emergency_contact_number', emergencyContactNumber);
    return m;
  }

  bool get isFilled => toPayload().isNotEmpty;
}

///****************************************************
/// Family member – /parties/:id/family-members
class FamilyMemberModel {
  String id;
  String fullName;
  String relationship;
  String dob;
  String phone;
  String email;
  String address;
  bool isDefault;

  FamilyMemberModel({
    this.id = '',
    this.fullName = '',
    this.relationship = '',
    this.dob = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.isDefault = false,
  });

  static const _relationships = {
    'spouse',
    'parent',
    'child',
    'sibling',
    'guardian',
    'other',
  };

  factory FamilyMemberModel.fromJson(Map<String, dynamic> j) =>
      FamilyMemberModel(
        id: _s(j['id']),
        fullName: _s(j['full_name']),
        relationship: _relationships.contains(_s(j['relationship']))
            ? _s(j['relationship'])
            : '',
        dob: _s(j['dob']).length >= 10
            ? _s(j['dob']).substring(0, 10)
            : _s(j['dob']),
        phone: _s(j['phone'])
            .replaceAll(RegExp(r'\D'), '')
            .replaceFirst(RegExp(r'^91(?=\d{10}$)'), ''),
        email: _s(j['email']),
        address: _s(j['address']),
        isDefault: _b(j['is_default']),
      );

  DateTime? get dobDate => _date(dob);

  Map<String, dynamic> toPayload() {
    final m = <String, dynamic>{
      'full_name': fullName.trim(),
      'relationship': relationship.isEmpty ? null : relationship,
      'is_default': isDefault,
    };
    _put(m, 'dob', dob);
    _put(m, 'phone', phone);
    _put(m, 'email', email);
    _put(m, 'address', address);
    return m;
  }
}

///****************************************************
/// Insurance policy – /parties/:id/insurance-policies
class InsurancePolicyModel {
  String id;
  String policyType;
  String policyHolderName;
  String policyNumber;
  String insuranceProvider;
  String premiumAmount;
  String periodFrom;
  String periodTo;
  String contactPerson;
  String coverageDetails;
  String claimHistory;

  InsurancePolicyModel({
    this.id = '',
    this.policyType = '',
    this.policyHolderName = '',
    this.policyNumber = '',
    this.insuranceProvider = '',
    this.premiumAmount = '',
    this.periodFrom = '',
    this.periodTo = '',
    this.contactPerson = '',
    this.coverageDetails = '',
    this.claimHistory = '',
  });

  static String _d(dynamic v) =>
      _s(v).length >= 10 ? _s(v).substring(0, 10) : _s(v);

  factory InsurancePolicyModel.fromJson(Map<String, dynamic> j) =>
      InsurancePolicyModel(
        id: _s(j['id']),
        policyType: _s(j['policy_type']),
        policyHolderName: _s(j['policy_holder_name']),
        policyNumber: _s(j['policy_number']).toUpperCase(),
        insuranceProvider: _s(j['insurance_provider']),
        premiumAmount: _s(j['premium_amount']),
        periodFrom: _d(j['policy_period_from']),
        periodTo: _d(j['policy_period_to']),
        contactPerson: _s(j['contact_person']),
        coverageDetails: _s(j['coverage_details']),
        claimHistory: _s(j['claim_history']),
      );

  DateTime? get fromDate => _date(periodFrom);

  DateTime? get toDate => _date(periodTo);

  bool get isExpired => toDate != null && toDate!.isBefore(DateTime.now());

  Map<String, dynamic> toPayload() {
    final m = <String, dynamic>{};
    _put(m, 'policy_type', policyType);
    _put(m, 'policy_holder_name', policyHolderName);
    _put(m, 'policy_number', policyNumber);
    _put(m, 'insurance_provider', insuranceProvider);
    _put(m, 'premium_amount', premiumAmount);
    _put(m, 'policy_period_from', periodFrom);
    _put(m, 'policy_period_to', periodTo);
    _put(m, 'contact_person', contactPerson);
    _put(m, 'coverage_details', coverageDetails);
    _put(m, 'claim_history', claimHistory);
    return m;
  }
}
