import 'package:pos_billing/helper/date_helper.dart';
import 'package:pos_billing/models/party/party_filter_model.dart';
import 'package:pos_billing/models/party/party_list_model.dart';

/// Client-side search + date range on the rows already loaded from the API.
/// Move these to query params once the backend supports search.
class PartySearchHelper {
  static List<PartyListModel> apply({
    required List<PartyListModel> parties,
    required String query,
    required PartySearchColumn column,
    DateTime? fromDate,
    DateTime? toDate,
  }) {
    final q = query.trim().toLowerCase();
    return parties.where((p) {
      if (!DateHelper.isWithinRange(p.activeFromDate, fromDate, toDate))
        return false;
      if (q.isEmpty) return true;
      return _valuesFor(p, column).any((v) => v.toLowerCase().contains(q));
    }).toList();
  }

  static List<String> _valuesFor(PartyListModel p, PartySearchColumn column) {
    switch (column) {
      case PartySearchColumn.partyCode:
        return [p.partyCode ?? ''];
      case PartySearchColumn.partyName:
        return [p.displayName];
      case PartySearchColumn.partyType:
        return [p.partyType ?? ''];
      case PartySearchColumn.partyCategory:
        return [p.partyCategory ?? ''];
      case PartySearchColumn.storeCode:
      case PartySearchColumn.storeName:
        return [p.storeId ?? ''];
      case PartySearchColumn.all:
        return [
          p.partyCode ?? '',
          p.displayName,
          p.partyType ?? '',
          p.partyCategory ?? '',
          p.storeId ?? '',
          p.phonePrimary ?? '',
          p.businessType ?? '',
        ];
    }
  }
}
