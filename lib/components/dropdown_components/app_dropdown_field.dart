import 'package:flutter/material.dart';
import 'package:pos_billing/components/text_field_components/field_label.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/input_decorations.dart';
import 'package:pos_billing/helper/validators.dart';
import 'package:pos_billing/models/common/dropdown_option.dart';

/// Single-select form dropdown (Party Type, Category, Payment Terms …).
class AppDropdownField<T> extends StatelessWidget {
  final String label;
  final String? hint;
  final T? value;
  final List<DropdownOption<T>> options;
  final ValueChanged<T?> onChanged;
  final bool isRequired;
  final bool enabled;

  const AppDropdownField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hint,
    this.isRequired = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    // keep the value only if it exists in the list (avoids Flutter assertion)
    final safeValue = options.any((o) => o.value == value) ? value : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(label: label, isRequired: isRequired),
        AppSpacing.gapXs,
        DropdownButtonFormField<T>(
          key: ValueKey(safeValue),
          initialValue: safeValue,
          isExpanded: true,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (v) => Validators.selection(v, isRequired: isRequired, fieldName: label),
          onChanged: enabled ? onChanged : null,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: COLORS.iconDefault),
          dropdownColor: COLORS.dropdownBackground,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          style: AppInputDecoration.inputText,
          decoration: AppInputDecoration.build(hint: hint ?? 'Select $label', locked: !enabled),
          items: options
              .map((o) => DropdownMenuItem<T>(
                    value: o.value,
                    child: Text(o.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ))
              .toList(),
        ),
      ],
    );
  }
}
