import 'package:flutter/material.dart';
import 'package:pos_billing/components/checkbox_components/selection_tile.dart';
import 'package:pos_billing/components/text_field_components/field_label.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/validators.dart';

/// Label + wrap of checkboxes (e.g. Business Associations). Validated like any field.
class CheckboxGroupField extends StatelessWidget {
  final String label;
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final bool isRequired;

  const CheckboxGroupField({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.isRequired = false,
  });

  @override
  Widget build(BuildContext context) {
    return FormField<Set<String>>(
      key: ValueKey(selected.length),
      initialValue: selected,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (v) =>
          Validators.selection(v, isRequired: isRequired, fieldName: label),
      builder: (state) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FieldLabel(label: label, isRequired: isRequired),
          AppSpacing.gapXxs,
          Wrap(
            spacing: AppSpacing.xs,
            children: options
                .map(
                  (o) => SelectionTile(
                    label: o,
                    selected: selected.contains(o),
                    isRadio: false,
                    compact: true,
                    onTap: () {
                      final next = {...selected};
                      next.contains(o) ? next.remove(o) : next.add(o);
                      onChanged(next);
                    },
                  ),
                )
                .toList(),
          ),
          if (state.hasError)
            Text(
              state.errorText!,
              style: const TextStyle(
                color: AppColors.inputErrorText,
                fontSize: 12,
              ),
            ),
        ],
      ),
    );
  }
}
