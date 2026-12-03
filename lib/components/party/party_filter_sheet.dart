import 'package:flutter/material.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/bottom_sheet_header.dart';
import 'package:pos_billing/components/date_components/date_range_field.dart';
import 'package:pos_billing/components/checkbox_components/selection_tile.dart';
import 'package:pos_billing/components/common/section_title.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/date_picker_helper.dart';
import 'package:pos_billing/models/party/party_filter_model.dart';

/// Filter bottom sheet: date range + customer type + business associations.
///
/// Usage: final result = await PartyFilterSheet.show(context, current);
class PartyFilterSheet extends StatefulWidget {
  final PartyFilterSelection initial;

  const PartyFilterSheet({super.key, required this.initial});

  static Future<PartyFilterSelection?> show(
    BuildContext context,
    PartyFilterSelection current,
  ) {
    return showModalBottomSheet<PartyFilterSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      builder: (_) => PartyFilterSheet(initial: current),
    );
  }

  @override
  State<PartyFilterSheet> createState() => _PartyFilterSheetState();
}

class _PartyFilterSheetState extends State<PartyFilterSheet> {
  late PartyFilterSelection selection = widget.initial;

  Future<void> pickFromDate() async {
    final picked = await DatePickerHelper.pickFromDate(
      context,
      fromDate: selection.fromDate,
      toDate: selection.toDate,
    );
    if (picked != null)
      setState(() => selection = selection.copyWith(fromDate: picked));
  }

  Future<void> pickToDate() async {
    final picked = await DatePickerHelper.pickToDate(
      context,
      fromDate: selection.fromDate,
      toDate: selection.toDate,
    );
    if (picked != null)
      setState(() => selection = selection.copyWith(toDate: picked));
  }

  void toggleStatus(CustomerStatusFilter s) {
    setState(() {
      selection = selection.status == s
          ? selection.copyWith(clearStatus: true)
          : selection.copyWith(status: s);
    });
  }

  void toggleAssociation(String a) {
    final set = {...selection.associations};
    set.contains(a) ? set.remove(a) : set.add(a);
    setState(() => selection = selection.copyWith(associations: set));
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BottomSheetHeader(
              title: 'Filter by',
              actionLabel: selection.isEmpty ? null : 'Reset',
              onAction: () =>
                  setState(() => selection = const PartyFilterSelection()),
            ),
            AppSpacing.gapSm,
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionTitle('Date range'),
                    AppSpacing.gapXxs,
                    DateRangeField(
                      fromDate: selection.fromDate,
                      toDate: selection.toDate,
                      onFromTap: pickFromDate,
                      onToTap: pickToDate,
                      onFromClear: () => setState(
                        () =>
                            selection = selection.copyWith(clearFromDate: true),
                      ),
                      onToClear: () => setState(
                        () => selection = selection.copyWith(clearToDate: true),
                      ),
                    ),
                    AppSpacing.gapLg,
                    const SectionTitle('Customer type'),
                    ...CustomerStatusFilter.values.map(
                      (s) => SelectionTile(
                        label: s.label,
                        selected: selection.status == s,
                        isRadio: true,
                        onTap: () => toggleStatus(s),
                      ),
                    ),
                    AppSpacing.gapLg,
                    const SectionTitle('Business associations'),
                    ...PartyFilterSelection.businessAssociationOptions.map(
                      (a) => SelectionTile(
                        label: a,
                        selected: selection.associations.contains(a),
                        isRadio: false,
                        onTap: () => toggleAssociation(a),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AppSpacing.gapLg,
            AppPrimaryButton(
              label: selection.isEmpty ? 'Apply' : 'Apply · ${selection.count}',
              onPressed: () => Navigator.pop(context, selection),
            ),
          ],
        ),
      ),
    );
  }
}
