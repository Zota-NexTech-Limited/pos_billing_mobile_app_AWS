import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:pos_billing/dao/address_dao.dart';
import 'package:pos_billing/dao/billing_dao.dart';
import 'package:pos_billing/dao/party_section_dao.dart';
import 'package:pos_billing/models/common/dropdown_option.dart';
import 'package:pos_billing/models/party/party_section.dart';
import 'package:pos_billing/models/party/party_section_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';

class IfscInfo {
  final String bank;
  final String bankCode;
  final String branch;
  const IfscInfo({
    required this.bank,
    required this.bankCode,
    required this.branch,
  });
}

class PincodeInfo {
  final String city;
  final String district;
  final String state;
  final String country;
  final List<String> localities;
  const PincodeInfo({
    required this.city,
    required this.district,
    required this.state,
    required this.country,
    required this.localities,
  });
}

/// CRUD for every party section – same endpoints and payloads as the web Create Party page.
class PartySectionRepository {
  PartySectionRepository._();
  static final PartySectionRepository instance = PartySectionRepository._();

  final PartySectionDao _dao = PartySectionDao();

  static const contactsRes = 'contact-persons';
  static const bankRes = 'bank-details';
  static const addressRes = 'addresses';
  static const familyRes = 'family-members';
  static const insuranceRes = 'insurance-policies';
  static const patientRes = 'patient-info';
  static const paymentRes = 'payment-term';
  static const accountingRes = 'accounting';

  ///****************************************************
  /// plumbing

  Future<List<Map<String, dynamic>>> _list(
    String partyId,
    String resource,
  ) async {
    final r = await _dao.list(partyId: partyId, resource: resource);
    if (r.statusCode == 404) return [];
    final json = BillingRepository.decode(r);
    if (!BillingRepository.ok(r))
      throw ApiException(
        BillingRepository.messageOf(json, "Couldn't load (${r.statusCode})"),
      );
    final data = json is Map ? json['data'] : json;
    if (data is Map) return [Map<String, dynamic>.from(data)];
    return BillingRepository.listOf(data);
  }

  Future<Map<String, dynamic>?> _single(String partyId, String resource) async {
    final list = await _list(partyId, resource);
    return list.isEmpty ? null : list.first;
  }

  /// POST (no id) or PATCH (id) – returns the record id.
  Future<String> _save(
    String partyId,
    String resource,
    String id,
    Map<String, dynamic> body,
  ) async {
    final http.Response r = id.isEmpty
        ? await _dao.create(partyId: partyId, resource: resource, body: body)
        : await _dao.update(
            partyId: partyId,
            resource: resource,
            id: id,
            body: body,
          );
    final json = BillingRepository.decode(r);
    if (!BillingRepository.ok(r))
      throw ApiException(
        BillingRepository.messageOf(json, "Couldn't save (${r.statusCode})"),
      );
    if (id.isNotEmpty) return id;
    final data = BillingRepository.dataMap(json);
    return data?['id']?.toString() ?? '';
  }

  Future<void> _delete(String partyId, String resource, String id) async {
    final r = await _dao.delete(partyId: partyId, resource: resource, id: id);
    if (!BillingRepository.ok(r)) {
      throw ApiException(
        BillingRepository.messageOf(
          BillingRepository.decode(r),
          "Couldn't delete (${r.statusCode})",
        ),
      );
    }
  }

  /// Fields of [next] that differ from [original] (a field left empty is simply not sent).
  static Map<String, dynamic> diff(
    Map<String, dynamic> original,
    Map<String, dynamic> next,
  ) => {
    for (final e in next.entries)
      if (original[e.key] != e.value) e.key: e.value,
  };

  /// New record → POST the full body. Existing record → PATCH only the changed fields, and no
  /// call at all when nothing changed. Returns the record id and whether anything was sent.
  Future<(String, bool)> _saveChanged(
    String partyId,
    String resource,
    String id,
    Map<String, dynamic> body,
    Map<String, dynamic>? original,
  ) async {
    if (id.isEmpty) return (await _save(partyId, resource, id, body), true);
    final changes = diff(original ?? const {}, body);
    if (changes.isEmpty) return (id, false);
    await _save(partyId, resource, id, changes);
    return (id, true);
  }

  /// Only one default per list: un-flag just the record that is default now (one small PATCH).
  /// [extra] = fields the endpoint needs alongside is_default (addresses need address_type).
  Future<void> _unsetDefault(
    String partyId,
    String resource,
    String id, [
    Map<String, dynamic> extra = const {},
  ]) async {
    if (id.isEmpty) return;
    final r = await _dao.update(
      partyId: partyId,
      resource: resource,
      id: id,
      body: {...extra, 'is_default': false},
    );
    if (!BillingRepository.ok(r)) {
      throw ApiException(
        BillingRepository.messageOf(
          BillingRepository.decode(r),
          "Couldn't update the default (${r.statusCode})",
        ),
      );
    }
  }

  /// Make one record the default – sends only is_default, and clears the current default.
  Future<void> _makeDefault(
    String partyId,
    String resource,
    String id,
    String? currentDefaultId, [
    Map<String, dynamic> extra = const {},
  ]) async {
    if (currentDefaultId != null && currentDefaultId != id) {
      await _unsetDefault(partyId, resource, currentDefaultId, extra);
    }
    await _save(partyId, resource, id, {...extra, 'is_default': true});
  }

  /// Id of the record that is default now (other than [exceptId]).
  static String? _defaultId<T>(
    List<T> all,
    String exceptId,
    String Function(T) idOf,
    bool Function(T) isDefault,
  ) {
    for (final r in all) {
      if (isDefault(r) && idOf(r) != exceptId) return idOf(r);
    }
    return null;
  }

  ///****************************************************
  /// Contacts (address lives in a party_address row, address_type 'contact')

  Future<List<ContactPersonModel>> contacts(String partyId) async {
    final results = await Future.wait([
      _list(partyId, contactsRes),
      _list(partyId, addressRes),
    ]);
    final addresses = {
      for (final a in results[1].map(PartyAddressFullModel.fromJson)) a.id: a,
    };
    return results[0]
        .map((j) => ContactPersonModel.fromJson(j, addresses))
        .toList();
  }

  /// [original] / [originalAddress] = the payloads when the form opened (null for a new contact).
  /// The address row is written only when the address changed; the contact only with its changes.
  Future<bool> saveContact(
    String partyId,
    ContactPersonModel c,
    List<ContactPersonModel> all, {
    Map<String, dynamic>? original,
    Map<String, dynamic>? originalAddress,
  }) async {
    var sent = false;
    String addressId = c.addressId;
    if (addressId.isNotEmpty || c.hasAddress) {
      final (id, changed) = await _saveChanged(
        partyId,
        addressRes,
        addressId,
        c.addressPayload(),
        originalAddress,
      );
      addressId = id;
      sent |= changed;
    }
    final becameDefault = c.isDefault && original?['is_default'] != true;
    if (becameDefault) {
      final current = _defaultId(all, c.id, (o) => o.id, (o) => o.isDefault);
      if (current != null) await _unsetDefault(partyId, contactsRes, current);
    }
    final (_, changed) = await _saveChanged(
      partyId,
      contactsRes,
      c.id,
      c.toPayload(addressId: addressId),
      original,
    );
    return sent || changed;
  }

  Future<void> setDefaultContact(
    String partyId,
    ContactPersonModel c,
    List<ContactPersonModel> all,
  ) => _makeDefault(
    partyId,
    contactsRes,
    c.id,
    _defaultId(all, c.id, (o) => o.id, (o) => o.isDefault),
  );

  Future<void> deleteContact(String partyId, ContactPersonModel c) async {
    await _delete(partyId, contactsRes, c.id);
    if (c.addressId.isNotEmpty) {
      try {
        await _delete(partyId, addressRes, c.addressId);
      } catch (_) {}
    }
  }

  ///****************************************************
  /// Banking

  Future<List<BankAccountModel>> bankAccounts(String partyId) async =>
      (await _list(partyId, bankRes)).map(BankAccountModel.fromJson).toList();

  Future<bool> saveBankAccount(
    String partyId,
    BankAccountModel b,
    List<BankAccountModel> all, {
    Map<String, dynamic>? original,
  }) async {
    if (b.isDefault && original?['is_default'] != true) {
      final current = _defaultId(all, b.id, (o) => o.id, (o) => o.isDefault);
      if (current != null) await _unsetDefault(partyId, bankRes, current);
    }
    final (_, changed) = await _saveChanged(
      partyId,
      bankRes,
      b.id,
      b.toPayload(),
      original,
    );
    return changed;
  }

  Future<void> setDefaultBankAccount(
    String partyId,
    BankAccountModel b,
    List<BankAccountModel> all,
  ) => _makeDefault(
    partyId,
    bankRes,
    b.id,
    _defaultId(all, b.id, (o) => o.id, (o) => o.isDefault),
  );

  Future<void> deleteBankAccount(String partyId, String id) =>
      _delete(partyId, bankRes, id);

  /// IFSC → bank details. null = code doesn't exist; throws when the service can't be reached.
  Future<IfscInfo?> lookupIfsc(String code) async {
    final r = await _dao.lookupIfsc(code);
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200)
      throw const ApiException('IFSC service unavailable');
    final j = jsonDecode(r.body);
    return IfscInfo(
      bank: j['BANK']?.toString() ?? '',
      bankCode: j['BANKCODE']?.toString() ?? '',
      branch: j['BRANCH']?.toString() ?? '',
    );
  }

  /// Loose match so "HDFC", "hdfc bank", "SBI" (initials) or the bank code all match.
  static bool bankNameMatches(String typed, IfscInfo info) {
    const noise = {
      'bank',
      'ltd',
      'limited',
      'the',
      'of',
      'co',
      'operative',
      'cooperative',
    };
    List<String> words(String s) => s
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    String core(String s) => words(s).where((w) => !noise.contains(w)).join();
    final t = core(typed);
    if (t.isEmpty) return true;
    final b = core(info.bank);
    final initials = words(
      info.bank,
    ).where((w) => w != 'of' && w != 'the').map((w) => w[0]).join();
    return b.contains(t) ||
        t.contains(b) ||
        t == initials ||
        t == info.bankCode.toLowerCase();
  }

  ///****************************************************
  /// Addresses (billing / shipping – 'contact' rows belong to contacts)

  Future<List<PartyAddressFullModel>> addresses(String partyId) async =>
      (await _list(partyId, addressRes))
          .map(PartyAddressFullModel.fromJson)
          .where(
            (a) => a.addressType == 'billing' || a.addressType == 'shipping',
          )
          .toList();

  /// Default is per address type (one default Pay To, one default Ship To).
  Future<bool> saveAddress(
    String partyId,
    PartyAddressFullModel a,
    List<PartyAddressFullModel> all, {
    Map<String, dynamic>? original,
  }) async {
    final typeChanged =
        original != null && original['address_type'] != a.addressType;
    if (a.isDefault && (original?['is_default'] != true || typeChanged)) {
      final sameType = all
          .where((o) => o.addressType == a.addressType)
          .toList();
      final current = _defaultId(
        sameType,
        a.id,
        (o) => o.id,
        (o) => o.isDefault,
      );
      if (current != null)
        await _unsetDefault(partyId, addressRes, current, {
          'address_type': a.addressType,
        });
    }
    final body = a.toPayload();
    final (_, changed) = await _saveChanged(
      partyId,
      addressRes,
      a.id,
      body,
      original,
    );
    return changed;
  }

  Future<void> setDefaultAddress(
    String partyId,
    PartyAddressFullModel a,
    List<PartyAddressFullModel> all,
  ) {
    final sameType = all.where((o) => o.addressType == a.addressType).toList();
    return _makeDefault(
      partyId,
      addressRes,
      a.id,
      _defaultId(sameType, a.id, (o) => o.id, (o) => o.isDefault),
      {'address_type': a.addressType},
    );
  }

  Future<void> deleteAddress(String partyId, String id) =>
      _delete(partyId, addressRes, id);

  Future<PincodeInfo?> lookupPincode(String pin) async {
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) return null;
    try {
      final r = await AddressDao().getAddressByPincode(pinCode: pin);
      final data = jsonDecode(r.body);
      if (data is List &&
          data.isNotEmpty &&
          data[0]['Status'] == 'Success' &&
          data[0]['PostOffice'] is List) {
        final offices = data[0]['PostOffice'] as List;
        if (offices.isEmpty) return null;
        final po = offices.first;
        final block = po['Block']?.toString() ?? '';
        return PincodeInfo(
          city: (block.isNotEmpty && block != 'NA')
              ? block
              : (po['District']?.toString() ?? ''),
          district: po['District']?.toString() ?? '',
          state: po['State']?.toString() ?? '',
          country: po['Country']?.toString() ?? '',
          localities: offices
              .map((o) => o['Name']?.toString() ?? '')
              .where((n) => n.isNotEmpty)
              .toList(),
        );
      }
    } catch (_) {}
    return null;
  }

  ///****************************************************
  /// Family / insurance

  Future<List<FamilyMemberModel>> familyMembers(String partyId) async =>
      (await _list(
        partyId,
        familyRes,
      )).map(FamilyMemberModel.fromJson).toList();

  Future<bool> saveFamilyMember(
    String partyId,
    FamilyMemberModel m,
    List<FamilyMemberModel> all, {
    Map<String, dynamic>? original,
  }) async {
    if (m.isDefault && original?['is_default'] != true) {
      final current = _defaultId(all, m.id, (o) => o.id, (o) => o.isDefault);
      if (current != null) await _unsetDefault(partyId, familyRes, current);
    }
    final (_, changed) = await _saveChanged(
      partyId,
      familyRes,
      m.id,
      m.toPayload(),
      original,
    );
    return changed;
  }

  Future<void> setDefaultFamilyMember(
    String partyId,
    FamilyMemberModel m,
    List<FamilyMemberModel> all,
  ) => _makeDefault(
    partyId,
    familyRes,
    m.id,
    _defaultId(all, m.id, (o) => o.id, (o) => o.isDefault),
  );

  Future<void> deleteFamilyMember(String partyId, String id) =>
      _delete(partyId, familyRes, id);

  Future<List<InsurancePolicyModel>> insurancePolicies(String partyId) async =>
      (await _list(
        partyId,
        insuranceRes,
      )).map(InsurancePolicyModel.fromJson).toList();

  Future<bool> saveInsurancePolicy(
    String partyId,
    InsurancePolicyModel p, {
    Map<String, dynamic>? original,
  }) async {
    final (_, changed) = await _saveChanged(
      partyId,
      insuranceRes,
      p.id,
      p.toPayload(),
      original,
    );
    return changed;
  }

  Future<void> deleteInsurancePolicy(String partyId, String id) =>
      _delete(partyId, insuranceRes, id);

  ///****************************************************
  /// Single-record sections

  Future<PatientInfoModel?> patientInfo(String partyId) async {
    final j = await _single(partyId, patientRes);
    return j == null ? null : PatientInfoModel.fromJson(j);
  }

  /// Returns (record id, whether anything was sent).
  Future<(String, bool)> savePatientInfo(
    String partyId,
    PatientInfoModel p, {
    Map<String, dynamic>? original,
  }) => _saveChanged(partyId, patientRes, p.id, p.toPayload(), original);

  Future<PaymentTermModel?> paymentTerm(String partyId) async {
    final j = await _single(partyId, paymentRes);
    return j == null ? null : PaymentTermModel.fromJson(j);
  }

  /// PUT replaces the record, so the whole (small) body is sent – but only when something changed.
  Future<bool> savePaymentTerm(
    String partyId,
    PaymentTermModel p, {
    Map<String, dynamic>? original,
  }) async {
    final body = p.toPayload();
    if (original != null &&
        diff(original, body).isEmpty &&
        diff(body, original).isEmpty)
      return false;
    final r = await _dao.put(
      partyId: partyId,
      resource: paymentRes,
      body: body,
    );
    if (!BillingRepository.ok(r)) {
      throw ApiException(
        BillingRepository.messageOf(
          BillingRepository.decode(r),
          "Couldn't save payment terms (${r.statusCode})",
        ),
      );
    }
    return true;
  }

  Future<AccountingModel?> accounting(String partyId) async {
    final j = await _single(partyId, accountingRes);
    return j == null ? null : AccountingModel.fromJson(j);
  }

  /// Active price lists (inactive ones hidden, except the party's own).
  Future<List<DropdownOption<String>>> priceLists({String keepId = ''}) async {
    final r = await BillingDao().getPriceLists();
    if (!BillingRepository.ok(r)) return [];
    final json = BillingRepository.decode(r);
    final list = BillingRepository.listOf(json is Map ? json['data'] : null);
    return list
        .where((p) => p['is_active'] != false || p['id']?.toString() == keepId)
        .map((p) {
          final type = p['pricelist_type']?.toString() ?? '';
          final name = p['name']?.toString() ?? '';
          return DropdownOption(
            value: p['id']?.toString() ?? '',
            label: type.isEmpty
                ? name
                : '$name (${type == 'purchase' ? 'Purchase' : 'Sales'})',
          );
        })
        .toList();
  }

  ///****************************************************
  /// Section ticks / counts for Party Details

  Future<Map<PartySection, PartySectionStatus>> statuses(
    String partyId,
    String? partyType,
  ) async {
    // a section that fails to load just shows as empty
    Future<Object?> safe(Future<Object?> f) async {
      try {
        return await f;
      } catch (_) {
        return null;
      }
    }

    final individual = partyType == 'individual';
    final results = await Future.wait<Object?>([
      safe(_list(partyId, contactsRes)),
      safe(_list(partyId, bankRes)),
      safe(paymentTerm(partyId)),
      safe(accounting(partyId)),
      safe(addresses(partyId)),
      if (individual) safe(patientInfo(partyId)) else Future.value(null),
      if (individual) safe(_list(partyId, familyRes)) else Future.value(null),
      if (individual)
        safe(_list(partyId, insuranceRes))
      else
        Future.value(null),
    ]);
    int count(Object? v) => v is List ? v.length : 0;
    return {
      PartySection.generalInfo: const PartySectionStatus(isComplete: true),
      PartySection.contacts: PartySectionStatus(recordCount: count(results[0])),
      PartySection.banking: PartySectionStatus(recordCount: count(results[1])),
      PartySection.payment: PartySectionStatus(
        isComplete: (results[2] as PaymentTermModel?)?.isFilled ?? false,
      ),
      PartySection.accounting: PartySectionStatus(
        isComplete: (results[3] as AccountingModel?)?.isFilled ?? false,
      ),
      PartySection.address: PartySectionStatus(recordCount: count(results[4])),
      PartySection.patientInfo: PartySectionStatus(
        isComplete: (results[5] as PatientInfoModel?)?.isFilled ?? false,
      ),
      PartySection.familyInfo: PartySectionStatus(
        recordCount: count(results[6]),
      ),
      PartySection.insurance: PartySectionStatus(
        recordCount: count(results[7]),
      ),
    };
  }
}
