/// Reusable validation for every input in the app.
///
/// Rules:
///  • Every function returns `null` when valid, otherwise the error message.
///  • `isRequired` decides what happens when the field is EMPTY:
///      true  -> "X is required"
///      false -> valid (field can be skipped)
///  • If something IS typed, the format is always checked (required or not).
class Validators {
  static final RegExp _nameRegex = RegExp(r"^[a-zA-Z][a-zA-Z .'\-]*$");
  static final RegExp _phoneRegex = RegExp(r'^[6-9]\d{9}$');
  static final RegExp _emailRegex = RegExp(
    r'^[\w.+\-]+@[a-zA-Z\d\-]+(\.[a-zA-Z\d\-]+)*\.[a-zA-Z]{2,}$',
  );
  static final RegExp _pincodeRegex = RegExp(r'^[1-9]\d{5}$');
  static final RegExp _panRegex = RegExp(r'^[A-Z]{5}\d{4}[A-Z]$');
  static final RegExp _gstinRegex = RegExp(
    r'^\d{2}[A-Z]{5}\d{4}[A-Z][1-9A-Z]Z[0-9A-Z]$',
  );
  static final RegExp _amountRegex = RegExp(r'^-?\d+(\.\d{1,2})?$');

  static bool _isEmpty(String? v) => v == null || v.trim().isEmpty;

  /// Empty check shared by all validators.
  static String? _requiredCheck(
    String? value,
    bool isRequired,
    String fieldName,
  ) {
    if (_isEmpty(value)) return isRequired ? '$fieldName is required' : null;
    return null;
  }

  ///****************************************************
  /// Generic

  static String? required(String? value, {String fieldName = 'This field'}) =>
      _isEmpty(value) ? '$fieldName is required' : null;

  static String? text(
    String? value, {
    bool isRequired = false,
    String fieldName = 'This field',
    int? minLength,
    int? maxLength,
  }) {
    if (_isEmpty(value)) return _requiredCheck(value, isRequired, fieldName);
    final v = value!.trim();
    if (minLength != null && v.length < minLength)
      return '$fieldName must be at least $minLength characters';
    if (maxLength != null && v.length > maxLength)
      return '$fieldName must be at most $maxLength characters';
    return null;
  }

  /// For dropdowns / pickers holding any value type.
  static String? selection<T>(
    T? value, {
    bool isRequired = false,
    String fieldName = 'This field',
  }) {
    if (value == null ||
        (value is String && value.isEmpty) ||
        (value is Iterable && value.isEmpty)) {
      return isRequired ? 'Please select $fieldName' : null;
    }
    return null;
  }

  ///****************************************************
  /// Specific formats

  static String? name(
    String? value, {
    bool isRequired = false,
    String fieldName = 'Name',
  }) {
    if (_isEmpty(value)) return _requiredCheck(value, isRequired, fieldName);
    final v = value!.trim();
    if (v.length < 2) return '$fieldName must be at least 2 characters';
    if (v.length > 100) return '$fieldName must be at most 100 characters';
    if (!_nameRegex.hasMatch(v)) return 'Enter a valid $fieldName';
    return null;
  }

  static String? phone(
    String? value, {
    bool isRequired = false,
    String fieldName = 'Phone number',
  }) {
    if (_isEmpty(value)) return _requiredCheck(value, isRequired, fieldName);
    if (!_phoneRegex.hasMatch(value!.trim()))
      return 'Enter a valid 10-digit phone number';
    return null;
  }

  static String? email(
    String? value, {
    bool isRequired = false,
    String fieldName = 'Email',
  }) {
    if (_isEmpty(value)) return _requiredCheck(value, isRequired, fieldName);
    if (!_emailRegex.hasMatch(value!.trim()))
      return 'Enter a valid email address';
    return null;
  }

  static String? pincode(
    String? value, {
    bool isRequired = false,
    String fieldName = 'Pincode',
  }) {
    if (_isEmpty(value)) return _requiredCheck(value, isRequired, fieldName);
    if (!_pincodeRegex.hasMatch(value!.trim()))
      return 'Enter a valid 6-digit pincode';
    return null;
  }

  static String? pan(
    String? value, {
    bool isRequired = false,
    String fieldName = 'PAN number',
  }) {
    if (_isEmpty(value)) return _requiredCheck(value, isRequired, fieldName);
    if (!_panRegex.hasMatch(value!.trim().toUpperCase()))
      return 'Enter a valid PAN (e.g. ABCDE1234F)';
    return null;
  }

  /// [pan] – when given, the PAN inside the GSTIN (chars 3-12) must match it.
  static String? gstin(
    String? value, {
    bool isRequired = false,
    String? pan,
    String fieldName = 'GST number',
  }) {
    if (_isEmpty(value)) return _requiredCheck(value, isRequired, fieldName);
    final v = value!.trim().toUpperCase();
    if (!_gstinRegex.hasMatch(v))
      return 'Enter a valid 15-character GST number';
    if (!_isEmpty(pan) && v.substring(2, 12) != pan!.trim().toUpperCase()) {
      return 'GST number does not match PAN';
    }
    return null;
  }

  static String? amount(
    String? value, {
    bool isRequired = false,
    bool allowNegative = true,
    String fieldName = 'Amount',
  }) {
    if (_isEmpty(value)) return _requiredCheck(value, isRequired, fieldName);
    final v = value!.trim();
    if (!_amountRegex.hasMatch(v))
      return 'Enter a valid amount (max 2 decimals)';
    if (!allowNegative && v.startsWith('-'))
      return '$fieldName cannot be negative';
    return null;
  }

  static String? latitude(String? value, {bool isRequired = false}) =>
      _coordinate(
        value,
        isRequired: isRequired,
        min: -90,
        max: 90,
        fieldName: 'Latitude',
      );

  static String? longitude(String? value, {bool isRequired = false}) =>
      _coordinate(
        value,
        isRequired: isRequired,
        min: -180,
        max: 180,
        fieldName: 'Longitude',
      );

  static String? _coordinate(
    String? value, {
    required bool isRequired,
    required double min,
    required double max,
    required String fieldName,
  }) {
    if (_isEmpty(value)) return _requiredCheck(value, isRequired, fieldName);
    final d = double.tryParse(value!.trim());
    if (d == null || d < min || d > max)
      return '$fieldName must be between ${min.toInt()} and ${max.toInt()}';
    return null;
  }

  static String? maxLength(
    String? value,
    int max, {
    bool isRequired = false,
    String fieldName = 'This field',
  }) =>
      text(value, isRequired: isRequired, fieldName: fieldName, maxLength: max);

  /// Date can't be in the future (e.g. date of birth).
  static String? pastDate(
    DateTime? value, {
    bool isRequired = false,
    String fieldName = 'Date',
  }) {
    if (value == null) return isRequired ? '$fieldName is required' : null;
    if (value.isAfter(DateTime.now()))
      return '$fieldName cannot be in the future';
    return null;
  }

  ///****************************************************
  /// Run several validators on one field, returns the first error.
  ///   validator: (v) => Validators.combine([
  ///     () => Validators.required(v, fieldName: 'Email'),
  ///     () => Validators.email(v),
  ///   ])
  static String? combine(List<String? Function()> validators) {
    for (final v in validators) {
      final error = v();
      if (error != null) return error;
    }
    return null;
  }
}
