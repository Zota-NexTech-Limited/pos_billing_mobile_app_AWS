import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/warehouse/get_warehouse_by_code_bloc/get_warehouse_by_code_bloc.dart';
import 'package:pos_billing/components/checkbox_components/selection_tile.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/bottom_sheet_header.dart';
import 'package:pos_billing/components/text_field_components/field_label.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/input_decorations.dart';
import 'package:pos_billing/helper/input_formatters.dart';
import 'package:pos_billing/helper/validators.dart';
import 'package:pos_billing/models/warehouse/warehouse_model.dart';

/// "Is Vendor For" – search warehouses by code (API) and select many.
/// Selected warehouses show as chips; their ids go to the backend.
class WarehouseMultiSelectField extends StatelessWidget {
  final String label;
  final String hint;
  final List<WarehouseModel> selected;
  final ValueChanged<List<WarehouseModel>> onChanged;
  final bool isRequired;

  /// Shows a loader while selected warehouses are being fetched by id (edit).
  final bool isLoading;

  const WarehouseMultiSelectField({
    super.key,
    required this.selected,
    required this.onChanged,
    this.label = 'Is Vendor For',
    this.hint = 'Type a warehouse code',
    this.isRequired = false,
    this.isLoading = false,
  });

  Future<void> _open(BuildContext context) async {
    final result = await showModalBottomSheet<List<WarehouseModel>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      // bloc provided for the sheet, same as providing while navigating
      builder: (_) => BlocProvider(
        create: (context) => GetWarehouseByCodeBloc(),
        child: _WarehouseSearchSheet(title: label, initial: selected),
      ),
    );
    if (result != null) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FieldLabel(label: label, isRequired: isRequired),
        AppSpacing.gapXs,
        FormField<List<WarehouseModel>>(
          key: ValueKey(selected.length),
          initialValue: selected,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (v) =>
              Validators.selection(v, isRequired: isRequired, fieldName: label),
          builder: (state) => InkWell(
            onTap: isLoading ? null : () => _open(context),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: InputDecorator(
              isEmpty: selected.isEmpty,
              decoration: AppInputDecoration.build(
                hint: hint,
                errorText: state.errorText,
                prefix: const Icon(
                  Icons.warehouse_outlined,
                  size: 20,
                  color: AppColors.inputPrefixIcon,
                ),
                suffix: isLoading
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        ),
                      )
                    : const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: AppColors.iconDefault,
                      ),
              ),
              child: selected.isEmpty
                  ? null
                  : Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: selected
                          .map(
                            (w) => _WarehouseChip(
                              warehouse: w,
                              onRemove: () => onChanged(
                                selected.where((e) => e.id != w.id).toList(),
                              ),
                            ),
                          )
                          .toList(),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WarehouseChip extends StatelessWidget {
  final WarehouseModel warehouse;
  final VoidCallback onRemove;

  const _WarehouseChip({required this.warehouse, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return InputChip(
      label: Text(warehouse.displayCode),
      labelStyle: const TextStyle(
        fontSize: 12,
        color: AppColors.primary,
        fontWeight: FontWeight.w600,
      ),
      backgroundColor: AppColors.navyLight,
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      deleteIconColor: AppColors.primary,
      onDeleted: onRemove,
    );
  }
}

///****************************************************
/// Bottom sheet: debounced search + select

class _WarehouseSearchSheet extends StatefulWidget {
  final String title;
  final List<WarehouseModel> initial;

  const _WarehouseSearchSheet({required this.title, required this.initial});

  @override
  State<_WarehouseSearchSheet> createState() => _WarehouseSearchSheetState();
}

class _WarehouseSearchSheetState extends State<_WarehouseSearchSheet> {
  static const Duration debounceDuration = Duration(milliseconds: 500);
  static const int minSearchLength = 3;

  late GetWarehouseByCodeBloc getWarehouseByCodeBloc;
  final TextEditingController searchController = TextEditingController();
  late final List<WarehouseModel> selected = [...widget.initial];

  Timer? debounce;
  bool isSearching = false;
  WarehouseModel? result;
  String? errorMessage;

  String get query => searchController.text.trim().toUpperCase();

  @override
  void initState() {
    super.initState();
    getWarehouseByCodeBloc = BlocProvider.of<GetWarehouseByCodeBloc>(context);
  }

  @override
  void dispose() {
    debounce?.cancel();
    searchController.dispose();
    super.dispose();
  }

  /// Debounce: call the API only after the user stops typing for 500 ms.
  void onSearchChanged(String _) {
    debounce?.cancel();
    setState(() {
      result = null;
      errorMessage = null;
      isSearching = query.length >= minSearchLength;
    });
    if (query.length < minSearchLength) return;
    debounce = Timer(debounceDuration, () {
      getWarehouseByCodeBloc.add(
        FetchWarehouseByCodeEvent(warehouseCode: query),
      );
    });
  }

  void onClear() {
    debounce?.cancel();
    searchController.clear();
    setState(() {
      result = null;
      errorMessage = null;
      isSearching = false;
    });
  }

  void onWarehouseStateChanged(
    BuildContext context,
    GetWarehouseByCodeState state,
  ) {
    // ignore responses for an older search text
    if (state is GetWarehouseByCodeLoadingState &&
        state.warehouseCode == query) {
      setState(() => isSearching = true);
    } else if (state is GetWarehouseByCodeSuccessState &&
        state.warehouseCode == query) {
      setState(() {
        isSearching = false;
        result = state.warehouse;
        errorMessage = null;
      });
    } else if (state is GetWarehouseByCodeFailedState &&
        state.warehouseCode == query) {
      setState(() {
        isSearching = false;
        result = null;
        errorMessage = state.message;
      });
    }
  }

  bool isSelected(WarehouseModel w) => selected.any((e) => e.id == w.id);

  void toggle(WarehouseModel w) {
    setState(() {
      isSelected(w)
          ? selected.removeWhere((e) => e.id == w.id)
          : selected.add(w);
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<GetWarehouseByCodeBloc, GetWarehouseByCodeState>(
      listener: onWarehouseStateChanged,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.md + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BottomSheetHeader(
              title: widget.title,
              actionLabel: selected.isEmpty ? null : 'Clear all',
              onAction: () => setState(selected.clear),
            ),
            AppSpacing.gapSm,
            AppSearchField(
              controller: searchController,
              hint: 'Type full warehouse code (e.g. HGJSUR0222)',
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [AppInputFormatters.upperCase],
              onChanged: onSearchChanged,
              onClear: onClear,
            ),
            AppSpacing.gapSm,
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _searchResult(),
                    if (selected.isNotEmpty) ...[
                      AppSpacing.gapMd,
                      Text(
                        'SELECTED (${selected.length})',
                        style: const TextStyle(
                          fontSize: 11.5,
                          letterSpacing: 0.6,
                          fontWeight: FontWeight.w700,
                          color: AppColors.iconDefault,
                        ),
                      ),
                      AppSpacing.gapXs,
                      ...selected.map(
                        (w) => _WarehouseRow(
                          warehouse: w,
                          selected: true,
                          onTap: () => toggle(w),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            AppSpacing.gapMd,
            AppPrimaryButton(
              label: selected.isEmpty ? 'Done' : 'Done · ${selected.length}',
              onPressed: () => Navigator.pop(context, selected),
            ),
          ],
        ),
      ),
    );
  }

  Widget _searchResult() {
    if (isSearching) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: AppColors.primary,
            ),
          ),
        ),
      );
    }
    if (errorMessage != null) {
      return _Hint(
        icon: Icons.search_off_rounded,
        text: errorMessage!,
        color: AppColors.error,
      );
    }
    if (result != null) {
      return _WarehouseRow(
        warehouse: result!,
        selected: isSelected(result!),
        onTap: () => toggle(result!),
      );
    }
    if (query.isNotEmpty && query.length < minSearchLength) {
      return const _Hint(
        icon: Icons.keyboard_rounded,
        text: 'Keep typing the warehouse code…',
      );
    }
    return const _Hint(
      icon: Icons.warehouse_outlined,
      text: 'Search a warehouse by its code and tap to select.',
    );
  }
}

class _WarehouseRow extends StatelessWidget {
  final WarehouseModel warehouse;
  final bool selected;
  final VoidCallback onTap;

  const _WarehouseRow({
    required this.warehouse,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      warehouse.warehouseName,
      warehouse.location,
    ].where((e) => (e ?? '').isNotEmpty).join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      decoration: BoxDecoration(
        color: selected ? AppColors.navyLight : AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.35)
              : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: SelectionTile(
              label: warehouse.displayCode,
              selected: selected,
              isRadio: false,
              onTap: onTap,
            ),
          ),
          if (subtitle.isNotEmpty)
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: Text(
                  subtitle,
                  maxLines: 2,
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.iconDefault,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _Hint({
    required this.icon,
    required this.text,
    this.color = AppColors.iconDefault,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          AppSpacing.gapXs,
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 13, color: color)),
          ),
        ],
      ),
    );
  }
}
