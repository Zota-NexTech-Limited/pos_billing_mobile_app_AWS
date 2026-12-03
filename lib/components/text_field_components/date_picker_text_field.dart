import 'package:flutter/material.dart';
import 'package:pos_billing/components/text_field_components/field_label.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/date_helper.dart';
import 'package:pos_billing/helper/input_decorations.dart';

/// Form date field (label + validated value). Opens the date picker on tap.
class DatePickerTextField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final bool isRequired;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final ValueChanged<DateTime?> onChanged;
  final String? Function(DateTime?)? validator;

  const DatePickerTextField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.isRequired = false,
    this.firstDate,
    this.lastDate,
    this.validator,
  });

  Future<void> _pick(BuildContext context) async {
    final first = firstDate ?? DateTime(1900);
    final last = lastDate ?? DateTime(2100);
    var initial = value ?? DateTime.now();
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(
            context,
          ).colorScheme.copyWith(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(label: label, isRequired: isRequired),
        AppSpacing.gapXs,
        FormField<DateTime>(
          key: ValueKey(value),
          initialValue: value,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator:
              validator ??
              (v) => isRequired && v == null ? '$label is required' : null,
          builder: (state) => InkWell(
            onTap: () => _pick(context),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: InputDecorator(
              isEmpty: value == null,
              decoration: AppInputDecoration.build(
                hint: 'dd/mm/yyyy',
                errorText: state.errorText,
                suffix: value == null
                    ? const Icon(
                        Icons.calendar_today_rounded,
                        size: 18,
                        color: AppColors.iconDefault,
                      )
                    : IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.iconDefault,
                        ),
                        onPressed: () => onChanged(null),
                      ),
              ),
              child: Text(
                value == null ? '' : DateHelper.format(value),
                style: AppInputDecoration.inputText,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
