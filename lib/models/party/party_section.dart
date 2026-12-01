import 'package:flutter/material.dart';

/// Sections of a party. Each section has its own CRUD API and its own screen.
/// [individualOnly] sections are hidden for Business parties.
/// [hasMultipleRecords] = section is a list (many contacts / accounts / addresses).
enum PartySection {
  generalInfo('General Info', 'Name, type, tax and address', Icons.description_outlined),
  contacts('Contacts', 'People to reach at this party', Icons.contact_page_outlined, hasMultipleRecords: true),
  banking('Banking', 'Bank accounts for payments', Icons.account_balance_outlined, hasMultipleRecords: true),
  payment('Payment', 'Credit limit and payment preferences', Icons.credit_card_outlined),
  accounting('Accounting', 'Ledger and accounting details', Icons.calculate_outlined),
  address('Address', 'Billing and shipping addresses', Icons.location_on_outlined, hasMultipleRecords: true),
  patientInfo('Patient Info', 'Medical details of the patient', Icons.monitor_heart_outlined, individualOnly: true),
  familyInfo('Family Info', 'Family members linked to the party', Icons.family_restroom_outlined,
      individualOnly: true, hasMultipleRecords: true),
  insurance('Insurance', 'Insurance policies', Icons.verified_user_outlined,
      individualOnly: true, hasMultipleRecords: true);

  final String label;
  final String description;
  final IconData icon;
  final bool individualOnly;
  final bool hasMultipleRecords;

  const PartySection(
    this.label,
    this.description,
    this.icon, {
    this.individualOnly = false,
    this.hasMultipleRecords = false,
  });

  /// Individual -> 9 sections, Business -> 6 sections.
  static List<PartySection> forPartyType(String? partyType) =>
      values.where((s) => !s.individualOnly || partyType == 'individual').toList();
}

/// Filled state of one section (comes from each section's API later).
class PartySectionStatus {
  final bool isComplete;
  final int recordCount;

  const PartySectionStatus({this.isComplete = false, this.recordCount = 0});

  static const empty = PartySectionStatus();
}
