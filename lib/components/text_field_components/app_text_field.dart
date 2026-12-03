import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pos_billing/components/text_field_components/field_label.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/input_decorations.dart';
import 'package:pos_billing/helper/input_formatters.dart';
import 'package:pos_billing/helper/validators.dart';

/// What kind of value the field holds. Decides keyboard, input limits,
/// prefix / suffix and validator automatically.
enum FieldType {
  text,
  name,
  phone,
  email,
  pincode,
  pan,
  gst,
  amount,
  latitude,
  longitude,
  multiline,
  locked,
}

/// The ONE text field used across the app.
///
///   AppTextField(controller: c, label: 'Full Name', type: FieldType.name, isRequired: true)
///   AppTextField(controller: c, label: 'Phone', type: FieldType.phone, isRequired: true,
///       leading: CountryCodeDropdown(value: code, onChanged: ...))
///   AppTextField(controller: c, label: 'Email Address', type: FieldType.email)
///   AppTextField(controller: c, label: 'GST Number', type: FieldType.gst, panValue: panController.text)
///   AppTextField(controller: c, label: 'Pincode', type: FieldType.pincode, isLoading: true)
///   AppTextField(controller: c, label: 'Area', suggestions: areaList)
///   AppTextField(controller: c, label: 'State', type: FieldType.locked)
///
/// [validator] overrides the built-in rule when you need something custom.
class AppTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final FieldType type;
  final String? hint;
  final bool isRequired;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final bool enabled;

  /// Error coming from outside (e.g. "Invalid pincode" from API).
  final String? errorText;

  /// Overrides the type's default max length (multiline default 250).
  final int? maxLength;

  /// Pincode: loader / green tick in the suffix.
  final bool isLoading;
  final bool isVerified;

  /// GST: PAN inside GSTIN must match this value.
  final String? panValue;

  /// Shows a ▼ menu of values the user can pick (still editable).
  final List<String> suggestions;

  /// Custom prefix / suffix (override the type's default).
  final Widget? prefix;
  final Widget? suffix;

  /// Separate widget shown to the LEFT of the input box, under the same label
  /// (e.g. CountryCodeDropdown for phone).
  final Widget? leading;

  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.type = FieldType.text,
    this.hint,
    this.isRequired = false,
    this.validator,
    this.onChanged,
    this.onTap,
    this.enabled = true,
    this.errorText,
    this.maxLength,
    this.isLoading = false,
    this.isVerified = false,
    this.panValue,
    this.suggestions = const [],
    this.prefix,
    this.suffix,
    this.leading,
  });

  ///****************************************************
  /// Per-type configuration

  String? _validate(String? v) {
    if (validator != null) return validator!(v);
    switch (type) {
      case FieldType.name:
        return Validators.name(v, isRequired: isRequired, fieldName: label);
      case FieldType.phone:
        return Validators.phone(v, isRequired: isRequired, fieldName: label);
      case FieldType.email:
        return Validators.email(v, isRequired: isRequired, fieldName: label);
      case FieldType.pincode:
        return Validators.pincode(v, isRequired: isRequired, fieldName: label);
      case FieldType.pan:
        return Validators.pan(v, isRequired: isRequired, fieldName: label);
      case FieldType.gst:
        return Validators.gstin(
          v,
          isRequired: isRequired,
          pan: panValue,
          fieldName: label,
        );
      case FieldType.amount:
        return Validators.amount(v, isRequired: isRequired, fieldName: label);
      case FieldType.latitude:
        return Validators.latitude(v, isRequired: isRequired);
      case FieldType.longitude:
        return Validators.longitude(v, isRequired: isRequired);
      case FieldType.multiline:
        return Validators.maxLength(
          v,
          _maxLength!,
          isRequired: isRequired,
          fieldName: label,
        );
      case FieldType.text:
      case FieldType.locked:
        return Validators.text(
          v,
          isRequired: isRequired,
          fieldName: label,
          maxLength: maxLength,
        );
    }
  }

  TextInputType get _keyboard => switch (type) {
    FieldType.name => TextInputType.name,
    FieldType.phone => TextInputType.phone,
    FieldType.email => TextInputType.emailAddress,
    FieldType.pincode => TextInputType.number,
    FieldType.amount => const TextInputType.numberWithOptions(
      decimal: true,
      signed: true,
    ),
    FieldType.latitude || FieldType.longitude =>
      const TextInputType.numberWithOptions(decimal: true, signed: true),
    FieldType.multiline => TextInputType.multiline,
    _ => TextInputType.text,
  };

  List<TextInputFormatter>? get _formatters => switch (type) {
    FieldType.phone || FieldType.pincode => [AppInputFormatters.digitsOnly],
    FieldType.pan || FieldType.gst => [
      AppInputFormatters.alphaNumeric,
      AppInputFormatters.upperCase,
    ],
    FieldType.amount => [AppInputFormatters.decimal],
    FieldType.latitude ||
    FieldType.longitude => [AppInputFormatters.coordinate],
    _ => null,
  };

  TextCapitalization get _capitalization => switch (type) {
    FieldType.name => TextCapitalization.words,
    FieldType.pan || FieldType.gst => TextCapitalization.characters,
    FieldType.multiline => TextCapitalization.sentences,
    _ => TextCapitalization.none,
  };

  int? get _maxLength =>
      maxLength ??
      switch (type) {
        FieldType.name => 100,
        FieldType.phone => 10,
        FieldType.pincode => 6,
        FieldType.pan => 10,
        FieldType.gst => 15,
        FieldType.multiline => 250,
        _ => null,
      };

  String? get _defaultHint => switch (type) {
    FieldType.phone => 'Enter phone number',
    FieldType.email => 'Enter email address',
    FieldType.pincode => 'Enter 6-digit pincode',
    FieldType.pan => 'ABCDE1234F',
    FieldType.gst => '22ABCDE1234F1Z5',
    FieldType.amount => '0.00',
    FieldType.locked => 'Auto-filled',
    _ => 'Enter ${label.toLowerCase()}',
  };

  Widget? get _prefix {
    if (prefix != null) return prefix;
    switch (type) {
      case FieldType.phone:
        return const Icon(
          Icons.phone_outlined,
          size: 20,
          color: AppColors.inputPrefixIcon,
        );
      case FieldType.pincode:
        return const Icon(
          Icons.location_on_outlined,
          size: 20,
          color: AppColors.inputPrefixIcon,
        );
      case FieldType.amount:
        return const Icon(
          Icons.currency_rupee_rounded,
          size: 18,
          color: AppColors.inputPrefixIcon,
        );
      default:
        return null;
    }
  }

  Widget? get _suffix {
    if (suffix != null) return suffix;
    if (isLoading) {
      return const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.primary,
          ),
        ),
      );
    }
    if (isVerified)
      return const Icon(
        Icons.check_circle_rounded,
        size: 20,
        color: AppColors.success,
      );
    if (type == FieldType.locked)
      return const Icon(
        Icons.lock_outline_rounded,
        size: 18,
        color: AppColors.iconDisabled,
      );
    if (suggestions.isNotEmpty) return _suggestionMenu();
    return null;
  }

  Widget _suggestionMenu() {
    return PopupMenuButton<String>(
      tooltip: 'Choose $label',
      icon: const Icon(
        Icons.keyboard_arrow_down_rounded,
        color: AppColors.iconDefault,
      ),
      color: AppColors.dropdownBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      onSelected: (value) {
        controller.text = value;
        onChanged?.call(value);
      },
      itemBuilder: (_) => suggestions
          .map(
            (s) => PopupMenuItem<String>(
              value: s,
              child: Text(
                s,
                style: TextStyle(
                  fontSize: 14,
                  color: s == controller.text
                      ? AppColors.primary
                      : AppColors.dropdownText,
                  fontWeight: s == controller.text
                      ? FontWeight.w600
                      : FontWeight.w400,
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  ///****************************************************

  @override
  Widget build(BuildContext context) {
    final isMultiline = type == FieldType.multiline;
    final isLocked = type == FieldType.locked;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(label: label, isRequired: isRequired),
        AppSpacing.gapXs,
        if (leading == null)
          _field(isMultiline, isLocked)
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leading!,
              AppSpacing.gapXs,
              Expanded(child: _field(isMultiline, isLocked)),
            ],
          ),
      ],
    );
  }

  Widget _field(bool isMultiline, bool isLocked) {
    return TextFormField(
      controller: controller,
      validator: _validate,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      keyboardType: _keyboard,
      inputFormatters: _formatters,
      textCapitalization: _capitalization,
      maxLength: _maxLength,
      minLines: isMultiline ? 3 : null,
      maxLines: isMultiline ? 5 : 1,
      readOnly: isLocked,
      enabled: enabled,
      onChanged: onChanged,
      onTap: onTap,
      textInputAction: isMultiline
          ? TextInputAction.newline
          : TextInputAction.next,
      style: AppInputDecoration.inputText,
      decoration: AppInputDecoration.build(
        hint: hint ?? _defaultHint,
        prefix: _prefix,
        suffix: _suffix,
        locked: isLocked,
        errorText: errorText,
        counterText: isMultiline
            ? null
            : '', // live 0/250 counter only for multiline
      ),
    );
  }
}
