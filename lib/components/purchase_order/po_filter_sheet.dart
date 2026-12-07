import 'package:flutter/material.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/bottom_sheet_header.dart';
import 'package:pos_billing/components/dropdown_components/app_dropdown_field.dart';
import 'package:pos_billing/components/text_field_components/field_label.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/input_decorations.dart';
import 'package:pos_billing/models/common/dropdown_option.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';

/// Filters for the PO item picker. Returns the new [PoItemFilter] (or null when dismissed).
///
///   final f = await PoFilterSheet.show(context, current: filter, options: options);
class PoFilterSheet extends StatefulWidget {
  final PoItemFilter current;
  final PoFilterOptions? options; // null while still loading
  final bool belowMinTab;

  const PoFilterSheet({
    super.key,
    required this.current,
    required this.options,
    required this.belowMinTab,
  });

  static Future<PoItemFilter?> show(
    BuildContext context, {
    required PoItemFilter current,
    required PoFilterOptions? options,
    required bool belowMinTab,
  }) {
    return showModalBottomSheet<PoItemFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusXl)),
      ),
      builder: (_) => PoFilterSheet(current: current, options: options, belowMinTab: belowMinTab),
    );
  }

  @override
  State<PoFilterSheet> createState() => _PoFilterSheetState();
}

class _PoFilterSheetState extends State<PoFilterSheet> {
  late String vendorId = widget.current.vendorId;
  late String category = widget.current.category;
  late String manufacturerId = widget.current.manufacturerId;
  late final TextEditingController moleculeController =
      TextEditingController(text: widget.current.molecule);
  late MinMaxFilter minMax = widget.current.minMax;
  late int? nearExpiryDays = widget.current.nearExpiryDays;
  late bool fastMoving = widget.current.fastMoving;

  static const List<int?> expiryChoices = [null, 30, 60, 90];

  @override
  void dispose() {
    moleculeController.dispose();
    super.dispose();
  }

  PoItemFilter result() {
    final o = widget.options;
    String vendorName = '';
    String manufacturerName = '';
    for (final v in o?.vendors ?? const <PoVendor>[]) {
      if (v.id == vendorId) vendorName = v.name;
    }
    for (final m in o?.manufacturers ?? const <PoManufacturer>[]) {
      if (m.id == manufacturerId) manufacturerName = m.name;
    }
    return PoItemFilter(
      vendorId: vendorId,
      vendorName: vendorName.isEmpty ? widget.current.vendorName : vendorName,
      category: category,
      manufacturerId: manufacturerId,
      manufacturerName: manufacturerName.isEmpty ? widget.current.manufacturerName : manufacturerName,
      molecule: moleculeController.text.trim(),
      minMax: minMax,
      nearExpiryDays: nearExpiryDays,
      fastMoving: fastMoving,
    );
  }

  void reset() {
    setState(() {
      vendorId = '';
      category = '';
      manufacturerId = '';
      moleculeController.clear();
      minMax = MinMaxFilter.any;
      nearExpiryDays = null;
      fastMoving = false;
    });
  }

  Widget chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
    selectedColor: AppColors.accentLight,
    labelStyle: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: selected ? AppColors.primary : AppColors.textPrimary,
    ),
    side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
    showCheckmark: false,
  );

  Widget hint(String text) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(text, style: const TextStyle(fontSize: 11.5, color: AppColors.iconDefault)),
  );

  @override
  Widget build(BuildContext context) {
    final o = widget.options;
    final belowMin = widget.belowMinTab;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BottomSheetHeader(title: 'Filter items', actionLabel: 'Reset', onAction: reset),
              Flexible(
                child: o == null
                    ? const Padding(
                        padding: EdgeInsets.all(AppSpacing.lg),
                        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                      )
                    : ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          0,
                          AppSpacing.md,
                          AppSpacing.md,
                        ),
                        children: [
                          AppDropdownField<String>(
                            label: 'Vendor',
                            hint: 'Any vendor',
                            value: vendorId.isEmpty ? null : vendorId,
                            options: [
                              const DropdownOption(value: '', label: 'Any vendor'),
                              ...o.vendors.map((v) => DropdownOption(value: v.id, label: v.name)),
                            ],
                            onChanged: (v) => setState(() => vendorId = v ?? ''),
                          ),
                          hint('Items whose preferred vendor (min-max level) is this vendor.'),
                          AppSpacing.gapMd,
                          const FieldLabel(label: 'Category'),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              chip('All', category.isEmpty, () => setState(() => category = '')),
                              ...o.categories.map(
                                (c) => chip(
                                  PoItemFilter.categoryLabel(c),
                                  category == c,
                                  () => setState(() => category = c),
                                ),
                              ),
                            ],
                          ),
                          AppSpacing.gapMd,
                          AppDropdownField<String>(
                            label: 'Manufacturer',
                            hint: 'Any manufacturer',
                            value: manufacturerId.isEmpty ? null : manufacturerId,
                            options: [
                              const DropdownOption(value: '', label: 'Any manufacturer'),
                              ...o.manufacturers.map(
                                (m) => DropdownOption(value: m.id, label: m.name),
                              ),
                            ],
                            onChanged: (v) => setState(() => manufacturerId = v ?? ''),
                          ),
                          if (!belowMin) ...[
                            AppSpacing.gapMd,
                            const FieldLabel(label: 'Molecule'),
                            const SizedBox(height: 6),
                            TextField(
                              controller: moleculeController,
                              style: AppInputDecoration.inputText,
                              decoration: AppInputDecoration.build(hint: 'e.g. Paracetamol'),
                            ),
                            AppSpacing.gapMd,
                            const FieldLabel(label: 'Min-max level'),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: MinMaxFilter.values
                                  .map((m) => chip(m.label, minMax == m, () => setState(() => minMax = m)))
                                  .toList(),
                            ),
                            AppSpacing.gapMd,
                            const FieldLabel(label: 'Near expiry (stock at this store)'),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: expiryChoices
                                  .map(
                                    (d) => chip(
                                      d == null ? 'Off' : '$d days',
                                      nearExpiryDays == d,
                                      () => setState(() => nearExpiryDays = d),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                          AppSpacing.gapMd,
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: fastMoving,
                            activeTrackColor: AppColors.primary,
                            onChanged: (v) => setState(() => fastMoving = v),
                            title: const Text(
                              'Fast moving first',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                            ),
                            subtitle: const Text(
                              'Sort by average daily sales (last 30 days)',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          if (belowMin)
                            hint('Molecule, min-max level and near-expiry filters are on the All Items tab.'),
                        ],
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.md),
                child: AppPrimaryButton(
                  label: 'Apply filters',
                  icon: Icons.filter_alt_rounded,
                  onPressed: o == null ? null : () => Navigator.pop(context, result()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
