import 'package:flutter/material.dart';
import 'package:pos_billing/components/checkbox_components/selection_tile.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/bottom_sheet_header.dart';
import 'package:pos_billing/components/text_field_components/field_label.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/input_decorations.dart';
import 'package:pos_billing/helper/validators.dart';
import 'package:pos_billing/models/common/dropdown_option.dart';

/// Searchable multi-select (e.g. "Is Vendor For" warehouse codes).
/// Tapping opens a bottom sheet with search + checkboxes; selection shows as chips.
class MultiSelectDropdownField<T> extends StatelessWidget {
  final String label;
  final String? hint;
  final List<DropdownOption<T>> options;
  final Set<T> selected;
  final ValueChanged<Set<T>> onChanged;
  final bool isRequired;

  const MultiSelectDropdownField({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.hint,
    this.isRequired = false,
  });

  Future<void> _open(BuildContext context) async {
    final result = await showModalBottomSheet<Set<T>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: COLORS.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusXl)),
      ),
      builder: (_) => _MultiSelectSheet<T>(title: label, options: options, initial: selected),
    );
    if (result != null) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final selectedOptions = options.where((o) => selected.contains(o.value)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(label: label, isRequired: isRequired),
        AppSpacing.gapXs,
        FormField<Set<T>>(
          key: ValueKey(selected.length),
          initialValue: selected,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (v) => Validators.selection(v, isRequired: isRequired, fieldName: label),
          builder: (state) => InkWell(
            onTap: () => _open(context),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: InputDecorator(
              isEmpty: selectedOptions.isEmpty,
              decoration: AppInputDecoration.build(
                hint: hint ?? 'Select $label',
                errorText: state.errorText,
                suffix: const Icon(Icons.keyboard_arrow_down_rounded, color: COLORS.iconDefault),
              ),
              child: selectedOptions.isEmpty
                  ? null
                  : Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: selectedOptions
                          .map((o) => InputChip(
                                label: Text(o.label),
                                labelStyle: const TextStyle(fontSize: 12, color: COLORS.primary, fontWeight: FontWeight.w600),
                                backgroundColor: COLORS.navyLight,
                                side: BorderSide.none,
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                deleteIconColor: COLORS.primary,
                                onDeleted: () => onChanged({...selected}..remove(o.value)),
                              ))
                          .toList(),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MultiSelectSheet<T> extends StatefulWidget {
  final String title;
  final List<DropdownOption<T>> options;
  final Set<T> initial;

  const _MultiSelectSheet({required this.title, required this.options, required this.initial});

  @override
  State<_MultiSelectSheet<T>> createState() => _MultiSelectSheetState<T>();
}

class _MultiSelectSheetState<T> extends State<_MultiSelectSheet<T>> {
  late final Set<T> selected = {...widget.initial};
  final TextEditingController searchController = TextEditingController();

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = searchController.text.trim().toLowerCase();
    final visible = widget.options.where((o) => o.label.toLowerCase().contains(q)).toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BottomSheetHeader(
            title: widget.title,
            actionLabel: selected.isEmpty ? null : 'Clear',
            onAction: () => setState(selected.clear),
          ),
          AppSpacing.gapSm,
          AppSearchField(
            controller: searchController,
            hint: 'Type to search',
            onChanged: (_) => setState(() {}),
            onClear: () => setState(searchController.clear),
          ),
          AppSpacing.gapSm,
          Flexible(
            child: visible.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: Text('No match found', style: TextStyle(color: COLORS.inputHint)),
                  )
                : ListView(
                    shrinkWrap: true,
                    children: visible
                        .map((o) => SelectionTile(
                              label: o.label,
                              selected: selected.contains(o.value),
                              isRadio: false,
                              onTap: () => setState(() {
                                selected.contains(o.value) ? selected.remove(o.value) : selected.add(o.value);
                              }),
                            ))
                        .toList(),
                  ),
          ),
          AppSpacing.gapMd,
          AppPrimaryButton(
            label: selected.isEmpty ? 'Done' : 'Done · ${selected.length}',
            onPressed: () => Navigator.pop(context, selected),
          ),
        ],
      ),
    );
  }
}
