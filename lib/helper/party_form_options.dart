import 'package:pos_billing/models/common/dropdown_option.dart';

/// Dropdown values for the party form.
/// TODO: replace the static lists with API data once the master-data APIs are available.
class PartyFormOptions {
  static const partyTypes = [
    DropdownOption(value: 'individual', label: 'Individual'),
    DropdownOption(value: 'business', label: 'Business'),
  ];

  static const partyCategories = [
    DropdownOption(value: 'retail', label: 'Retail'),
    DropdownOption(value: 'wholesale', label: 'Wholesale'),
    DropdownOption(value: 'hospital', label: 'Hospital'),
    DropdownOption(value: 'govt', label: 'Govt'),
    DropdownOption(value: 'institutional', label: 'Institutional'),
  ];

  static const groupIds = <DropdownOption<String>>[
    DropdownOption(value: 'group_1', label: 'Group 1'),
    DropdownOption(value: 'group_2', label: 'Group 2'),
  ];

  static const businessAssociations = [
    'E-commerce',
    'Vendor',
    'Corporate',
    'Store',
    'Inter Company Vendor',
  ];

  static const acquiredSources = [
    DropdownOption(value: 'referral', label: 'Referral'),
    DropdownOption(value: 'online', label: 'Online'),
    DropdownOption(value: 'social_media', label: 'Social Media'),
  ];

  // values as accepted by POST /parties
  static const gstRegistrationTypes = [
    DropdownOption(value: 'registered', label: 'Registered'),
    DropdownOption(value: 'unregistered', label: 'Unregistered'),
    DropdownOption(value: 'composition', label: 'Composition'),
    DropdownOption(value: 'sez', label: 'SEZ'),
    DropdownOption(value: 'uin', label: 'UIN'),
    DropdownOption(value: 'ecommerce_operator', label: 'E-commerce Operator'),
  ];

  static const paymentTerms = [
    DropdownOption(value: 'immediate', label: 'Immediate'),
    DropdownOption(value: 'net_15', label: 'Net 15'),
    DropdownOption(value: 'net_30', label: 'Net 30'),
    DropdownOption(value: 'net_60', label: 'Net 60'),
  ];

  static const shippingMethods = [
    DropdownOption(value: 'standard', label: 'Standard'),
    DropdownOption(value: 'express', label: 'Express'),
    DropdownOption(value: 'overnight', label: 'Overnight'),
  ];

  static const sectors = [
    DropdownOption(value: 'pharma', label: 'Pharma'),
    DropdownOption(value: 'healthcare', label: 'Healthcare'),
    DropdownOption(value: 'retail', label: 'Retail'),
    DropdownOption(value: 'fmcg', label: 'FMCG'),
    DropdownOption(value: 'other', label: 'Other'),
  ];
}
