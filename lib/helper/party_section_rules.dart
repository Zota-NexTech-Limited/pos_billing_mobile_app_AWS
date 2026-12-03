import 'package:pos_billing/models/common/dropdown_option.dart';

/// Format rules + dropdown options for the party sections – same as the web Create Party page.
class PartyRules {
  static final RegExp name = RegExp(r"^[A-Za-z][A-Za-z .'-]*$");
  static const String nameMessage =
      "Name can contain only letters, spaces, and . ' -";
  static final RegExp phone = RegExp(r'^[6-9]\d{9}$');
  static const String phoneMessage =
      'Enter a valid 10-digit mobile number starting with 6-9';
  static final RegExp email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp pan = RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$');
  static final RegExp gstin = RegExp(
    r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][0-9A-Z]Z[0-9A-Z]$',
  );
  static final RegExp ifsc = RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$');
  static final RegExp accountNumber = RegExp(r'^\d{9,18}$');
  static final RegExp fssai = RegExp(r'^[0-9]{14}$');
  static final RegExp pincode = RegExp(r'^\d{6}$');
  static final RegExp policyNumber = RegExp(r'^(?=.*\d)[A-Z0-9/-]{5,30}$');
  static const String policyNumberMessage =
      'Policy number must be 5–30 characters: letters, digits, / or - (with at least one digit)';

  static final RegExp uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  /// ID proof number format per ID proof type.
  static const Map<String, (String, String, int)> idProofRules = {
    'aadhar': (r'^[2-9][0-9]{11}$', '12-digit Aadhaar number', 12),
    'pan': (
      r'^[A-Z]{5}[0-9]{4}[A-Z]$',
      '10-character PAN (e.g. ABCDE1234F)',
      10,
    ),
    'passport': (
      r'^[A-Z][0-9]{7}$',
      '8-character passport no. (e.g. A1234567)',
      8,
    ),
    'voter': (
      r'^[A-Z]{3}[0-9]{7}$',
      '10-character Voter ID (e.g. ABC1234567)',
      10,
    ),
  };

  /// "" / null → null (optional field left empty is valid).
  static String? check(String? v, RegExp re, String message) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return null;
    return re.hasMatch(s) ? null : message;
  }

  static String? requiredName(String? v, String what) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return '$what is required';
    return name.hasMatch(s) ? null : nameMessage;
  }

  static String? phoneOptional(String? v) => check(v, phone, phoneMessage);

  static String? emailOptional(String? v) =>
      check(v, email, 'Enter a valid email address');

  /// Amount ≥ 0 (optional).
  static String? amountOptional(String? v, {double? max, String? maxMessage}) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return null;
    final d = double.tryParse(s);
    if (d == null || d < 0) return 'Enter an amount of 0 or more';
    if (max != null && d > max) return maxMessage ?? 'Enter a value up to $max';
    return null;
  }

  ///****************************************************
  /// Options

  static const paymentTerms = [
    DropdownOption(value: 'cod', label: 'Cash on Delivery'),
    DropdownOption(value: 'advance', label: 'Advance'),
    DropdownOption(value: 'net_7', label: 'Net 7'),
    DropdownOption(value: 'net_15', label: 'Net 15'),
    DropdownOption(value: 'net_30', label: 'Net 30'),
    DropdownOption(value: 'net_45', label: 'Net 45'),
    DropdownOption(value: 'net_60', label: 'Net 60'),
    DropdownOption(value: 'net_90', label: 'Net 90'),
  ];

  static const discountGroups = [
    DropdownOption(value: 'group-a', label: 'Group A'),
    DropdownOption(value: 'group-b', label: 'Group B'),
    DropdownOption(value: 'group-c', label: 'Group C'),
  ];

  static const genders = [
    DropdownOption(value: 'male', label: 'Male'),
    DropdownOption(value: 'female', label: 'Female'),
    DropdownOption(value: 'other', label: 'Other'),
  ];

  static const bloodGroups = [
    DropdownOption(value: 'a_pos', label: 'A+'),
    DropdownOption(value: 'a_neg', label: 'A-'),
    DropdownOption(value: 'b_pos', label: 'B+'),
    DropdownOption(value: 'b_neg', label: 'B-'),
    DropdownOption(value: 'ab_pos', label: 'AB+'),
    DropdownOption(value: 'ab_neg', label: 'AB-'),
    DropdownOption(value: 'o_pos', label: 'O+'),
    DropdownOption(value: 'o_neg', label: 'O-'),
  ];

  static const idProofTypes = [
    DropdownOption(value: 'aadhar', label: 'Aadhar'),
    DropdownOption(value: 'pan', label: 'PAN Card'),
    DropdownOption(value: 'passport', label: 'Passport'),
    DropdownOption(value: 'voter', label: "Voter's ID"),
  ];

  static const relationships = [
    DropdownOption(value: 'spouse', label: 'Spouse'),
    DropdownOption(value: 'parent', label: 'Parent'),
    DropdownOption(value: 'child', label: 'Child'),
    DropdownOption(value: 'sibling', label: 'Sibling'),
    DropdownOption(value: 'guardian', label: 'Guardian'),
    DropdownOption(value: 'other', label: 'Other'),
  ];

  static const policyTypes = [
    DropdownOption(value: 'health', label: 'Health'),
    DropdownOption(value: 'life', label: 'Life'),
    DropdownOption(value: 'vehicle', label: 'Vehicle'),
    DropdownOption(value: 'property', label: 'Property'),
    DropdownOption(value: 'travel', label: 'Travel'),
    DropdownOption(value: 'other', label: 'Other'),
  ];

  static const insuranceProviders = [
    DropdownOption(value: 'star-health', label: 'Star Health'),
    DropdownOption(value: 'hdfc-ergo', label: 'HDFC Ergo'),
    DropdownOption(value: 'new-india-assurance', label: 'New India Assurance'),
    DropdownOption(value: 'bajaj-allianz', label: 'Bajaj Allianz'),
    DropdownOption(value: 'icici-lombard', label: 'ICICI Lombard'),
    DropdownOption(value: 'united-india', label: 'United India'),
    DropdownOption(value: 'oriental-insurance', label: 'Oriental Insurance'),
  ];

  /// Label for a stored value; keeps unknown saved values readable.
  static String labelOf(List<DropdownOption<String>> options, String value) {
    for (final o in options) {
      if (o.value == value) return o.label;
    }
    return value;
  }

  /// Options plus the saved value if it isn't one of them (so a dropdown never drops it).
  static List<DropdownOption<String>> withSaved(
    List<DropdownOption<String>> options,
    String value,
    String fallbackLabel,
  ) {
    if (value.isEmpty || options.any((o) => o.value == value)) return options;
    return [
      ...options,
      DropdownOption(
        value: value,
        label: uuid.hasMatch(value) ? fallbackLabel : value,
      ),
    ];
  }
}
