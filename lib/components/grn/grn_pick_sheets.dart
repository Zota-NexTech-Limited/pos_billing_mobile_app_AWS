import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pos_billing/components/billing/status_pill.dart';
import 'package:pos_billing/components/common/bottom_sheet_header.dart';
import 'package:pos_billing/components/purchase_order/po_card.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/date_helper.dart';
import 'package:pos_billing/models/grn/grn_models.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/grn_repository.dart';
import 'package:pos_billing/repository/purchase_order_repository.dart';

Future<T?> _sheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: AppColors.cardBackground,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusXl)),
  ),
  builder: (_) => child,
);

///****************************************************
/// "New GRN" – against a PO, or without one

class GrnNewChoiceSheet extends StatelessWidget {
  final int receivablePoCount;
  const GrnNewChoiceSheet({super.key, required this.receivablePoCount});

  static Future<GrnMode?> show(BuildContext context, {required int receivablePoCount}) =>
      _sheet<GrnMode>(context, GrnNewChoiceSheet(receivablePoCount: receivablePoCount));

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const BottomSheetHeader(title: 'New goods receipt'),
            AppSpacing.gapSm,
            _ChoiceTile(
              icon: Icons.local_shipping_outlined,
              title: 'Against a purchase order',
              subtitle: receivablePoCount == 0
                  ? 'No purchase orders are waiting for goods'
                  : '$receivablePoCount purchase order${receivablePoCount == 1 ? '' : 's'} '
                        'waiting for goods – items and quantities are filled in',
              onTap: () => Navigator.pop(context, GrnMode.purchaseOrder),
            ),
            AppSpacing.gapSm,
            _ChoiceTile(
              icon: Icons.inventory_2_outlined,
              title: 'Without a purchase order',
              subtitle: 'Pick the vendor and add the products that arrived',
              onTap: () => Navigator.pop(context, GrnMode.standalone),
            ),
            AppSpacing.gapSm,
            _ChoiceTile(
              icon: Icons.swap_horiz_rounded,
              title: 'From a store transfer',
              subtitle: 'Enter the other store’s sales invoice number – items, batches and '
                  'prices are filled in',
              onTap: () => Navigator.pop(context, GrnMode.salesInvoice),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ChoiceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Ink(
          padding: AppSpacing.card,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.navyLight,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
                child: Icon(icon, color: AppColors.iconPrimary),
              ),
              AppSpacing.gapSm,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.iconDefault),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.iconDefault),
            ],
          ),
        ),
      ),
    );
  }
}

///****************************************************
/// Pick the purchase order to receive

class GrnPoPickerSheet extends StatefulWidget {
  final List<PurchaseOrderModel> orders;
  final String selectedId;

  const GrnPoPickerSheet({super.key, required this.orders, required this.selectedId});

  static Future<PurchaseOrderModel?> show(
    BuildContext context, {
    required List<PurchaseOrderModel> orders,
    String selectedId = '',
  }) => _sheet<PurchaseOrderModel>(
    context,
    GrnPoPickerSheet(orders: orders, selectedId: selectedId),
  );

  @override
  State<GrnPoPickerSheet> createState() => _GrnPoPickerSheetState();
}

class _GrnPoPickerSheetState extends State<GrnPoPickerSheet> {
  final TextEditingController search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = search.text.trim().toLowerCase();
    final list = widget.orders
        .where(
          (o) =>
              q.isEmpty ||
              o.poNumber.toLowerCase().contains(q) ||
              o.vendorName.toLowerCase().contains(q),
        )
        .toList();
    return _SearchSheetFrame(
      title: 'Choose purchase order',
      search: AppSearchField(
        controller: search,
        hint: 'Search PO no, vendor',
        onChanged: (_) => setState(() {}),
        onClear: () => setState(search.clear),
      ),
      emptyText: widget.orders.isEmpty
          ? 'No purchase orders are waiting for goods'
          : 'No purchase orders found',
      itemCount: list.length,
      itemBuilder: (context, i) {
        final o = list[i];
        return ListTile(
          contentPadding: EdgeInsets.zero,
          onTap: () => Navigator.pop(context, o),
          title: Text(
            o.poNumber.isEmpty ? 'Purchase order' : o.poNumber,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          subtitle: Text(
            '${o.vendorName.isEmpty ? 'Vendor' : o.vendorName} · '
            '${DateHelper.format(o.orderDate ?? o.created)} · ${Money.format(o.totalAmount)}',
            style: const TextStyle(fontSize: 12),
          ),
          trailing: o.id == widget.selectedId
              ? const Icon(Icons.check_circle_rounded, color: AppColors.primary)
              : StatusPill(label: o.status.label, color: poStatusColor(o.status)),
        );
      },
    );
  }
}

///****************************************************
/// Pick the vendor (standalone GRN) – GET /vendors?warehouse_id

class GrnVendorPickerSheet extends StatefulWidget {
  final String selectedId;
  const GrnVendorPickerSheet({super.key, required this.selectedId});

  static Future<PoVendor?> show(BuildContext context, {String selectedId = ''}) =>
      _sheet<PoVendor>(context, GrnVendorPickerSheet(selectedId: selectedId));

  @override
  State<GrnVendorPickerSheet> createState() => _GrnVendorPickerSheetState();
}

class _GrnVendorPickerSheetState extends State<GrnVendorPickerSheet> {
  final TextEditingController search = TextEditingController();
  List<PoVendor>? vendors;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => error = null);
    try {
      final list = await PurchaseOrderRepository.instance.vendors();
      if (mounted) setState(() => vendors = list);
    } catch (e) {
      if (mounted) {
        setState(() => error = e is ApiException ? e.message : "Couldn't load vendors");
      }
    }
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = search.text.trim().toLowerCase();
    final list = (vendors ?? const <PoVendor>[])
        .where(
          (v) =>
              q.isEmpty ||
              v.name.toLowerCase().contains(q) ||
              v.code.toLowerCase().contains(q) ||
              v.gstin.toLowerCase().contains(q),
        )
        .toList();
    return _SearchSheetFrame(
      title: 'Choose vendor',
      search: AppSearchField(
        controller: search,
        hint: 'Search vendor name, code, GSTIN',
        onChanged: (_) => setState(() {}),
        onClear: () => setState(search.clear),
      ),
      loading: vendors == null && error == null,
      error: error,
      onRetry: load,
      emptyText: 'No vendors found',
      itemCount: list.length,
      itemBuilder: (context, i) {
        final v = list[i];
        return ListTile(
          contentPadding: EdgeInsets.zero,
          onTap: () => Navigator.pop(context, v),
          title: Text(v.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          subtitle: Text(
            [v.code, v.gstin].where((e) => e.isNotEmpty).join(' · '),
            style: const TextStyle(fontSize: 12),
          ),
          trailing: v.id == widget.selectedId
              ? const Icon(Icons.check_circle_rounded, color: AppColors.primary)
              : null,
        );
      },
    );
  }
}

///****************************************************
/// Search a product to receive (standalone GRN)

class GrnProductSearchSheet extends StatefulWidget {
  final Set<String> addedIds;
  const GrnProductSearchSheet({super.key, required this.addedIds});

  static Future<PoCatalogItem?> show(BuildContext context, {Set<String> addedIds = const {}}) =>
      _sheet<PoCatalogItem>(context, GrnProductSearchSheet(addedIds: addedIds));

  @override
  State<GrnProductSearchSheet> createState() => _GrnProductSearchSheetState();
}

class _GrnProductSearchSheetState extends State<GrnProductSearchSheet> {
  final TextEditingController search = TextEditingController();
  Timer? debounce;
  int seq = 0;
  bool loading = false;
  String? error;
  List<PoCatalogItem> results = [];

  @override
  void dispose() {
    debounce?.cancel();
    search.dispose();
    super.dispose();
  }

  void onChanged(String _) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 350), run);
    setState(() {});
  }

  Future<void> run() async {
    final term = search.text.trim();
    final mine = ++seq;
    if (term.length < 2) {
      setState(() {
        results = [];
        loading = false;
        error = null;
      });
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final found = await GrnRepository.instance.searchProducts(term);
      if (!mounted || mine != seq) return;
      setState(() {
        results = found;
        loading = false;
      });
    } catch (e) {
      if (!mounted || mine != seq) return;
      setState(() {
        loading = false;
        error = e is ApiException ? e.message : "Couldn't search items";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final typed = search.text.trim().length >= 2;
    return _SearchSheetFrame(
      title: 'Add product',
      search: AppSearchField(
        controller: search,
        hint: 'Search product name or code',
        autofocus: true,
        onChanged: onChanged,
        onClear: () {
          search.clear();
          onChanged('');
        },
      ),
      loading: loading,
      error: error,
      onRetry: run,
      emptyText: typed ? 'No products found' : 'Type at least 2 letters to search',
      itemCount: results.length,
      itemBuilder: (context, i) {
        final c = results[i];
        final added = widget.addedIds.contains(c.id);
        return ListTile(
          contentPadding: EdgeInsets.zero,
          enabled: !added,
          onTap: () => Navigator.pop(context, c),
          title: Text(
            c.item.displayName,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          subtitle: Text(
            [
              c.item.itemCode,
              if (c.uomName.isNotEmpty) c.uomName,
              if (c.gstPct > 0) 'GST ${formatQty(c.gstPct)}%',
            ].join(' · '),
            style: const TextStyle(fontSize: 12),
          ),
          trailing: added
              ? const Text(
                  'Added',
                  style: TextStyle(fontSize: 12, color: AppColors.iconDefault),
                )
              : const Icon(Icons.add_circle_outline_rounded, color: AppColors.primary),
        );
      },
    );
  }
}

///****************************************************
/// Shared frame: header, search, then a list / loader / message

class _SearchSheetFrame extends StatelessWidget {
  final String title;
  final Widget search;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  final String emptyText;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  const _SearchSheetFrame({
    required this.title,
    required this.search,
    required this.emptyText,
    required this.itemCount,
    required this.itemBuilder,
    this.loading = false,
    this.error,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (loading) {
      body = const Center(child: CircularProgressIndicator(color: AppColors.primary));
    } else if (error != null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.error)),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      );
    } else if (itemCount == 0) {
      body = Center(
        child: Text(emptyText, style: const TextStyle(color: AppColors.iconDefault)),
      );
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.lg),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.divider),
        itemBuilder: itemBuilder,
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
              child: BottomSheetHeader(title: title),
            ),
            AppSpacing.gapXs,
            Padding(padding: AppSpacing.screen, child: search),
            AppSpacing.gapXs,
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
