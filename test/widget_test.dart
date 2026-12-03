import 'package:flutter_test/flutter_test.dart';
import 'package:pos_billing/models/party/party_list_model.dart';

void main() {
  test('parses party list model', () {
    final party = PartyListModel.fromJson({
      'id': '1',
      'party_code': 'TMP-1',
      'party_type': 'business',
      'business_type': 'Vendor,Inter Company Vendor,Store',
      'first_name': 'Revanth',
      'opening_balance': '0.00',
      'is_active': true,
      'vendor_for': ['a', 'b'],
      'created': '2026-08-11T12:34:07.890Z',
    });

    expect(party.displayName, 'Revanth');
    expect(party.initials, 'R');
    expect(party.businessTypes, ['Vendor', 'Inter Company Vendor', 'Store']);
    expect(party.vendorFor, ['a', 'b']);
  });
}
