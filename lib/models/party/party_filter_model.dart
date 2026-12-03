/// Column used by the "All columns" dropdown next to the search box.
enum PartySearchColumn {
  all('All columns'),
  partyCode('Party Code'),
  partyName('Party Name'),
  partyType('Party Type'),
  partyCategory('Party Category'),
  storeCode('Store Code'),
  storeName('Store Name');

  final String label;
  const PartySearchColumn(this.label);
}

enum CustomerStatusFilter {
  active('Active Customers'),
  inactive('Inactive Customers');

  final String label;
  const CustomerStatusFilter(this.label);
}

/// Everything selected in the filter bottom sheet.
/// Date range is applied on the loaded list.
/// Customer type / business associations are UI only – backend doesn't support them yet.
class PartyFilterSelection {
  static const List<String> businessAssociationOptions = [
    'E-commerce',
    'Vendor',
    'Corporate',
    'Store',
    'Inter Company Vendor',
  ];

  final DateTime? fromDate;
  final DateTime? toDate;
  final CustomerStatusFilter? status;
  final Set<String> associations;

  const PartyFilterSelection({
    this.fromDate,
    this.toDate,
    this.status,
    this.associations = const {},
  });

  int get count =>
      (fromDate == null && toDate == null ? 0 : 1) +
      (status == null ? 0 : 1) +
      associations.length;

  bool get isEmpty => count == 0;

  PartyFilterSelection copyWith({
    DateTime? fromDate,
    bool clearFromDate = false,
    DateTime? toDate,
    bool clearToDate = false,
    CustomerStatusFilter? status,
    bool clearStatus = false,
    Set<String>? associations,
  }) {
    return PartyFilterSelection(
      fromDate: clearFromDate ? null : (fromDate ?? this.fromDate),
      toDate: clearToDate ? null : (toDate ?? this.toDate),
      status: clearStatus ? null : (status ?? this.status),
      associations: associations ?? this.associations,
    );
  }
}
