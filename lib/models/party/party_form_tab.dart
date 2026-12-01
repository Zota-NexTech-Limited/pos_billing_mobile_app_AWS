import 'package:flutter/material.dart';

/// Tabs of the Add / Edit Party form.
/// [individualOnly] tabs are hidden when Party Type = Business.
enum PartyFormTab {
  generalInfo('General Info', Icons.description_outlined),
  contacts('Contacts', Icons.contact_page_outlined),
  banking('Banking', Icons.account_balance_outlined),
  payment('Payment', Icons.credit_card_outlined),
  accounting('Accounting', Icons.calculate_outlined),
  address('Address', Icons.location_on_outlined),
  patientInfo('Patient Info', Icons.person_outline_rounded, individualOnly: true),
  familyInfo('Family Info', Icons.family_restroom_outlined, individualOnly: true),
  insurance('Insurance', Icons.verified_user_outlined, individualOnly: true);

  final String label;
  final IconData icon;
  final bool individualOnly;

  const PartyFormTab(this.label, this.icon, {this.individualOnly = false});

  /// Individual -> 9 tabs, Business -> 6 tabs.
  static List<PartyFormTab> forPartyType(String partyType) =>
      values.where((t) => !t.individualOnly || partyType == 'individual').toList();
}
