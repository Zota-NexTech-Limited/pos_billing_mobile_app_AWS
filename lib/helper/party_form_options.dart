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
    DropdownOption(value: 'distributor', label: 'Distributor'),
    DropdownOption(value: 'institution', label: 'Institution'),
  ];

  static const groupIds = <DropdownOption<String>>[
    DropdownOption(value: 'default', label: 'Default Group'),
  ];

  static const businessAssociations = ['E-commerce', 'Vendor', 'Corporate', 'Store', 'Inter Company Vendor'];

  static const warehouses = [
    DropdownOption(value: 'wh0001', label: 'WH0001 – warehouse wh0001'),
    DropdownOption(value: 'HGJSUR0222', label: 'HGJSUR0222 – Zota Healthcare (Gujarat)'),
    DropdownOption(value: 'HGJSUR0333', label: 'HGJSUR0333 – Zota Healthcare WH'),
  ];

  static const acquiredSources = [
    DropdownOption(value: 'walk_in', label: 'Walk-in'),
    DropdownOption(value: 'referral', label: 'Referral'),
    DropdownOption(value: 'online', label: 'Online'),
    DropdownOption(value: 'advertisement', label: 'Advertisement'),
    DropdownOption(value: 'other', label: 'Other'),
  ];

  static const gstRegistrationTypes = [
    DropdownOption(value: 'unregistered', label: 'Unregistered'),
    DropdownOption(value: 'regular', label: 'Registered – Regular'),
    DropdownOption(value: 'composition', label: 'Registered – Composition'),
    DropdownOption(value: 'consumer', label: 'Consumer'),
    DropdownOption(value: 'overseas', label: 'Overseas'),
    DropdownOption(value: 'sez', label: 'SEZ'),
  ];

  static const paymentTerms = [
    DropdownOption(value: 'due_on_receipt', label: 'Due on receipt'),
    DropdownOption(value: 'net_7', label: 'Net 7'),
    DropdownOption(value: 'net_15', label: 'Net 15'),
    DropdownOption(value: 'net_30', label: 'Net 30'),
    DropdownOption(value: 'net_45', label: 'Net 45'),
    DropdownOption(value: 'net_60', label: 'Net 60'),
  ];

  static const shippingMethods = [
    DropdownOption(value: 'self_pickup', label: 'Self pickup'),
    DropdownOption(value: 'own_delivery', label: 'Own delivery'),
    DropdownOption(value: 'courier', label: 'Courier'),
    DropdownOption(value: 'transport', label: 'Transport'),
  ];

  static const sectors = [
    DropdownOption(value: 'pharma', label: 'Pharma'),
    DropdownOption(value: 'healthcare', label: 'Healthcare'),
    DropdownOption(value: 'retail', label: 'Retail'),
    DropdownOption(value: 'fmcg', label: 'FMCG'),
    DropdownOption(value: 'other', label: 'Other'),
  ];
}
