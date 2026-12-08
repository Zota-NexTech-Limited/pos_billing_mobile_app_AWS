import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pos_billing/dao/billing_dao.dart';
import 'package:pos_billing/dao/warehouse_dao.dart';
import 'package:pos_billing/helper/app_session.dart';
import 'package:pos_billing/helper/invoice/invoice_html_builder.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';
import 'package:pos_billing/models/return_bill/credit_note_model.dart';
import 'package:pos_billing/repository/billing_repository.dart';

/// Builds the printable tax invoice HTML for a saved bill.
///
/// Template: assets/billing_invoice_templet/pos_tax_invoice.html
/// Logo:     assets/image/playstore.png (embedded as a data URI)
/// Shop:     GET /warehouse/:id  (cached for the session)
/// Customer: GET /parties/:id + GET /parties/:id/addresses
class InvoicePrintRepository {
  InvoicePrintRepository._();
  static final InvoicePrintRepository instance = InvoicePrintRepository._();

  static const String templateAsset =
      'assets/billing_invoice_templet/pos_tax_invoice.html';
  static const String logoAsset = 'assets/image/playstore.png';

  /// Printed under "Terms" – the block is hidden while this is empty.
  static const String terms = '';

  final WarehouseDao _warehouseDao = WarehouseDao();
  final BillingDao _billingDao = BillingDao();
  final BillingRepository _repo = BillingRepository.instance;

  String? _template;
  String? _logo;
  InvoiceShop? _shop;
  String? _shopWarehouseId;

  /// Tax invoice for a sale.
  Future<String> buildHtml(SaleDetailModel detail) => _build(
    InvoiceDocument.sale(detail),
    partyId: detail.sale.customerPartyId,
    name: detail.sale.customerName,
    phone: detail.sale.customerPhone,
  );

  /// Credit note for a return bill – same template.
  Future<String> buildReturnHtml(CreditNoteDetailModel detail) => _build(
    InvoiceDocument.creditNote(detail),
    partyId: detail.note.customerPartyId,
    name: detail.note.customerName,
    phone: detail.note.customerPhone,
  );

  Future<String> _build(
    InvoiceDocument doc, {
    required String partyId,
    required String name,
    required String phone,
  }) async {
    final results = await Future.wait<Object>([
      _loadTemplate(),
      _loadLogo(),
      _loadShop(),
      _loadCustomer(partyId, name, phone),
    ]);
    return InvoiceHtmlBuilder.build(
      template: results[0] as String,
      logoSrc: results[1] as String,
      shop: results[2] as InvoiceShop,
      customer: results[3] as InvoiceCustomer,
      doc: doc,
      terms: terms,
    );
  }

  Future<String> _loadTemplate() async =>
      _template ??= await rootBundle.loadString(templateAsset);

  Future<String> _loadLogo() async {
    if (_logo != null) return _logo!;
    try {
      final bytes = await rootBundle.load(logoAsset);
      _logo = 'data:image/png;base64,${base64Encode(bytes.buffer.asUint8List())}';
    } catch (_) {
      _logo = '';
    }
    return _logo!;
  }

  /// This store's name / address / GSTIN (cached) – also used by the Paytm machine receipt.
  Future<InvoiceShop> shop() => _loadShop();

  Future<InvoiceShop> _loadShop() async {
    final wid = AppSession.warehouseId;
    if (_shop != null && _shopWarehouseId == wid) return _shop!;
    if (wid.isEmpty) return const InvoiceShop();
    try {
      final r = await _warehouseDao.getWarehouseById(warehouseId: wid);
      final m = BillingRepository.dataMap(BillingRepository.decode(r));
      if (!BillingRepository.ok(r) || m == null) return const InvoiceShop();

      String v(String k) => (m[k] ?? '').toString().trim();
      final gstin = v('tax_code').toUpperCase();
      final state = v('state');
      final pincode = v('pincode');
      final place = [
        v('address'),
        v('area'),
        v('city'),
        v('district'),
        state,
      ].where((p) => p.isNotEmpty).join(', ');

      _shop = InvoiceShop(
        name: v('warehouse_name'),
        address: pincode.isEmpty ? place : '$place - $pincode',
        phone: [
          v('phone_primary'),
          v('phone_secondary'),
        ].where((p) => p.isNotEmpty).join(' / '),
        gstin: gstin,
        pan: v('pan').toUpperCase(),
        state: state,
        stateCode: _stateCode(gstin, state),
      );
      _shopWarehouseId = wid;
      return _shop!;
    } catch (_) {
      return const InvoiceShop();
    }
  }

  Future<InvoiceCustomer> _loadCustomer(
    String id,
    String name,
    String mobile,
  ) async {
    var address = '';
    if (id.isEmpty) return InvoiceCustomer(name: name, mobile: mobile);

    await Future.wait([
      () async {
        try {
          final r = await _billingDao.getParty(partyId: id);
          final m = BillingRepository.dataMap(BillingRepository.decode(r));
          if (BillingRepository.ok(r) && m != null) {
            if (name.isEmpty) name = BillingRepository.partyDisplayName(m);
            if (mobile.isEmpty) mobile = (m['phone_primary'] ?? '').toString();
          }
        } catch (_) {}
      }(),
      () async {
        try {
          final list = await _repo.partyAddresses(id); // billing + default first
          if (list.isNotEmpty) address = list.first.fullAddress;
        } catch (_) {}
      }(),
    ]);
    return InvoiceCustomer(name: name, mobile: mobile, address: address);
  }

  /// GST state code: first two digits of the GSTIN, else looked up from the state name.
  static String _stateCode(String gstin, String state) {
    if (gstin.length >= 2 && RegExp(r'^\d{2}').hasMatch(gstin)) {
      return gstin.substring(0, 2);
    }
    return _gstStateCodes[state.toLowerCase().trim()] ?? '';
  }

  static const Map<String, String> _gstStateCodes = {
    'jammu and kashmir': '01',
    'himachal pradesh': '02',
    'punjab': '03',
    'chandigarh': '04',
    'uttarakhand': '05',
    'haryana': '06',
    'delhi': '07',
    'rajasthan': '08',
    'uttar pradesh': '09',
    'bihar': '10',
    'sikkim': '11',
    'arunachal pradesh': '12',
    'nagaland': '13',
    'manipur': '14',
    'mizoram': '15',
    'tripura': '16',
    'meghalaya': '17',
    'assam': '18',
    'west bengal': '19',
    'jharkhand': '20',
    'odisha': '21',
    'chhattisgarh': '22',
    'madhya pradesh': '23',
    'gujarat': '24',
    'dadra and nagar haveli and daman and diu': '26',
    'maharashtra': '27',
    'karnataka': '29',
    'goa': '30',
    'lakshadweep': '31',
    'kerala': '32',
    'tamil nadu': '33',
    'puducherry': '34',
    'andaman and nicobar islands': '35',
    'telangana': '36',
    'andhra pradesh': '37',
    'ladakh': '38',
  };
}
