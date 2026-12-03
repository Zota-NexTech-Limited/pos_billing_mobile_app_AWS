import 'package:flutter/material.dart';
import 'package:pos_billing/components/dropdown_components/column_selector_dropdown.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/models/party/party_filter_model.dart';

/// Column selector + search field (sits inside the header).
class PartySearchBar extends StatelessWidget {
  final TextEditingController controller;
  final PartySearchColumn column;
  final ValueChanged<PartySearchColumn> onColumnChanged;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onSearchCleared;

  const PartySearchBar({
    super.key,
    required this.controller,
    required this.column,
    required this.onColumnChanged,
    required this.onSearchChanged,
    required this.onSearchCleared,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AppDropdownSelector<PartySearchColumn>(
          value: column,
          items: PartySearchColumn.values,
          labelOf: (c) => c.label,
          onSelected: onColumnChanged,
          width: 128,
        ),
        AppSpacing.gapXs,
        Expanded(
          child: AppSearchField(
            controller: controller,
            hint: column == PartySearchColumn.all
                ? 'Search parties'
                : 'Search ${column.label.toLowerCase()}',
            onChanged: onSearchChanged,
            onClear: onSearchCleared,
          ),
        ),
      ],
    );
  }
}
