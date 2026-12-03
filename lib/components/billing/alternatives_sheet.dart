import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pos_billing/components/billing/billing_sheet.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/info_chip.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/billing_lookup_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';

/// A target item for Alternatives (an item on the bill, or one searched here).
class AltTarget {
  final String itemId;
  final String label;
  const AltTarget(this.itemId, this.label);
}

/// Alternatives (web "A"): items sharing a molecule with the target, most-shared first, each
/// with live stock. Returns the alternative the cashier picked – the bill then opens the item
/// sheet on it.
class AlternativesSheet extends StatefulWidget {
  final AltTarget? target;
  final List<AltTarget> itemsOnBill;
  final Set<String> itemIdsOnBill;

  const AlternativesSheet({
    super.key,
    this.target,
    this.itemsOnBill = const [],
    this.itemIdsOnBill = const {},
  });

  static Future<ItemSearchModel?> show(
    BuildContext context, {
    AltTarget? target,
    List<AltTarget> itemsOnBill = const [],
    Set<String> itemIdsOnBill = const {},
  }) {
    return BillingSheet.show<ItemSearchModel>(
      context,
      builder: (_) => AlternativesSheet(
        target: target,
        itemsOnBill: itemsOnBill,
        itemIdsOnBill: itemIdsOnBill,
      ),
    );
  }

  @override
  State<AlternativesSheet> createState() => _AlternativesSheetState();
}

class _AlternativesSheetState extends State<AlternativesSheet> {
  final repo = BillingRepository.instance;
  late AltTarget? target = widget.target;

  // target search
  final searchController = TextEditingController();
  Timer? debounce;
  int seq = 0;
  List<ItemSearchModel> searchResults = [];
  bool searching = false;

  // alternatives
  List<AlternativeItemModel> alternatives = [];
  bool loading = false;
  String? error;

  @override
  void initState() {
    super.initState();
    if (target != null) load();
  }

  @override
  void dispose() {
    debounce?.cancel();
    searchController.dispose();
    super.dispose();
  }

  void setTarget(AltTarget t) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => target = t);
    load();
  }

  Future<void> load() async {
    final t = target;
    if (t == null) return;
    setState(() {
      loading = true;
      error = null;
      alternatives = [];
    });
    try {
      final list = await repo.alternatives(t.itemId);
      if (mounted && target?.itemId == t.itemId)
        setState(() => alternatives = list);
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted)
        setState(() => error = 'Failed to load alternatives for this item');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void onSearch(String v) {
    debounce?.cancel();
    final q = v.trim();
    if (q.length < 2) {
      seq++;
      setState(() {
        searchResults = [];
        searching = false;
      });
      return;
    }
    setState(() => searching = true);
    debounce = Timer(const Duration(milliseconds: 350), () async {
      final id = ++seq;
      final found = await repo.searchItems(q);
      if (!mounted || id != seq) return;
      setState(() {
        searchResults = found;
        searching = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = target;
    return BillingSheet(
      title: t == null ? 'Alternatives' : 'Alternatives for ${t.label}',
      actionLabel: t == null ? null : 'Change item',
      onAction: t == null ? null : () => setState(() => target = null),
      child: t == null ? pickTargetView() : alternativesView(),
    );
  }

  Widget pickTargetView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: AppSearchField(
            controller: searchController,
            hint: 'Search an item to see its alternatives',
            onChanged: onSearch,
            onClear: () {
              searchController.clear();
              onSearch('');
            },
          ),
        ),
        SizedBox(
          height: 3,
          child: searching
              ? const LinearProgressIndicator(
                  minHeight: 2,
                  color: AppColors.primary,
                  backgroundColor: Colors.transparent,
                )
              : null,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              if (searchController.text.trim().length < 2 &&
                  widget.itemsOnBill.isNotEmpty) ...[
                const Text(
                  'ITEMS ON THIS BILL',
                  style: TextStyle(
                    fontSize: 11.5,
                    letterSpacing: 0.6,
                    color: AppColors.iconDefault,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                AppSpacing.gapXs,
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: widget.itemsOnBill
                      .map(
                        (i) => ActionChip(
                          label: Text(i.label),
                          avatar: const Icon(
                            Icons.swap_horiz_rounded,
                            size: 16,
                            color: AppColors.primary,
                          ),
                          labelStyle: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                          backgroundColor: AppColors.cardBackground,
                          side: const BorderSide(color: AppColors.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          onPressed: () => setTarget(i),
                        ),
                      )
                      .toList(),
                ),
              ],
              if (searchController.text.trim().length < 2 &&
                  widget.itemsOnBill.isEmpty)
                const SheetHint(
                  icon: Icons.swap_horiz_rounded,
                  title: 'Find substitutes',
                  message:
                      'Search a medicine to see items with the same molecule.',
                ),
              for (final r in searchResults) ...[
                _ItemTile(
                  title: r.displayName,
                  subtitle: [
                    r.itemCode,
                    if (r.genericName.isNotEmpty) r.genericName,
                  ].join('  ·  '),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.iconDefault,
                  ),
                  onTap: () => setTarget(
                    AltTarget(
                      r.id,
                      r.itemCode.isNotEmpty ? r.itemCode : r.itemName,
                    ),
                  ),
                ),
                AppSpacing.gapXs,
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget alternativesView() {
    if (loading)
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          strokeWidth: 2.4,
        ),
      );
    if (error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHint(
              icon: Icons.cloud_off_rounded,
              title: "Couldn't load alternatives",
              message: error!,
            ),
            AppPrimaryButton(
              label: 'Try again',
              icon: Icons.refresh_rounded,
              expand: false,
              height: 44,
              onPressed: load,
            ),
          ],
        ),
      );
    }
    if (alternatives.isEmpty) {
      return const SheetHint(
        icon: Icons.search_off_rounded,
        title: 'No alternatives',
        message: 'No other active item shares a molecule with this one.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      itemCount: alternatives.length,
      separatorBuilder: (_, _) => AppSpacing.gapXs,
      itemBuilder: (context, i) {
        final a = alternatives[i];
        final it = a.item;
        final onBill = widget.itemIdsOnBill.contains(it.id);
        final stock = a.availQty;
        final out = stock != null && stock <= 0;
        return _ItemTile(
          title: it.displayName,
          subtitle: [
            it.itemCode,
            if (it.genericName.isNotEmpty) it.genericName,
          ].join('  ·  '),
          extra: Wrap(
            spacing: AppSpacing.xs,
            children: [
              InfoChip(
                label: stock == null
                    ? 'Stock —'
                    : (out ? 'Out of stock' : '${Money.qty(stock)} in stock'),
                icon: Icons.inventory_rounded,
                style: out ? InfoChipStyle.secondary : InfoChipStyle.primary,
              ),
              if (it.unitPrice > 0)
                InfoChip(
                  label: Money.format(it.unitPrice),
                  style: InfoChipStyle.tertiary,
                ),
            ],
          ),
          trailing: onBill
              ? const InfoChip(label: 'On bill', icon: Icons.check_rounded)
              : FilledButton(
                  onPressed: out ? null : () => Navigator.pop(context, it),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                  child: const Text(
                    'Use',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
        );
      },
    );
  }
}

class _ItemTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? extra;
  final Widget trailing;
  final VoidCallback? onTap;

  const _ItemTile({
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.extra,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Ink(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.navyLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.medication_rounded,
                  size: 20,
                  color: AppColors.primary,
                ),
              ),
              AppSpacing.gapSm,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.inputHint,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (extra != null) ...[AppSpacing.gapXs, extra!],
                  ],
                ),
              ),
              AppSpacing.gapXs,
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}
