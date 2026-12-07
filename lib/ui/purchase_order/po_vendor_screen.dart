import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/purchase_order/purchase_order_bloc/purchase_order_bloc.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/billing/bill_bottom_bar.dart';
import 'package:pos_billing/components/billing/bill_section_card.dart';
import 'package:pos_billing/components/common/bottom_sheet_header.dart';
import 'package:pos_billing/components/common/confirm_dialog.dart';
import 'package:pos_billing/components/dropdown_components/app_dropdown_field.dart';
import 'package:pos_billing/components/text_field_components/field_label.dart';
import 'package:pos_billing/components/text_field_components/search_text_field.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_session.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/date_helper.dart';
import 'package:pos_billing/helper/input_decorations.dart';
import 'package:pos_billing/helper/input_formatters.dart';
import 'package:pos_billing/helper/po_cart_store.dart';
import 'package:pos_billing/models/billing/billing_lookup_models.dart';
import 'package:pos_billing/models/common/dropdown_option.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';

/// Step 3 – select the vendor and place the PO.
///
/// The preferred vendor (the min-max rule's default vendor, else the item's own) is picked
/// automatically; it can be changed. Placing = create the PO + send it to the vendor.
class PoVendorScreen extends StatefulWidget {
  const PoVendorScreen({super.key});

  @override
  State<PoVendorScreen> createState() => _PoVendorScreenState();
}

class _PoVendorScreenState extends State<PoVendorScreen> {
  late PurchaseOrderBloc bloc;
  final PoCartStore cart = PoCartStore.instance;

  List<PoVendor> vendors = [];
  bool vendorsLoading = true;
  String? vendorsError;

  PoVendor? selected;
  PoVendorSetup? setup;
  bool setupLoading = false;
  String? setupError;

  // Document details – same fields as the web PO header.
  final DateTime documentDate = DateHelper.dateOnly(DateTime.now()); // fixed: today
  DateTime expectedDelivery = DateHelper.dateOnly(DateTime.now()); // "Due Date"
  final TextEditingController refInvoiceController = TextEditingController();
  DateTime? refInvoiceDate;
  final TextEditingController remarksController = TextEditingController();
  bool placing = false; // a place or save-draft request is running (locks the screen)
  bool savingDraft = false; // …and it is the draft one (which button spins)

  // GST Number (required, as on web) / GST Type. Filled from the vendor, editable; typing a
  // GSTIN before a vendor is chosen finds the vendor it belongs to.
  final TextEditingController gstController = TextEditingController();
  String gstType = '';
  int gstLookupSeq = 0;
  bool gstLookingUp = false;
  String gstRegisteredName = '';
  bool gstNotFound = false;

  @override
  void initState() {
    super.initState();
    bloc = BlocProvider.of<PurchaseOrderBloc>(context);
    bloc.add(const LoadPoVendorsEvent());
  }

  @override
  void dispose() {
    remarksController.dispose();
    gstController.dispose();
    refInvoiceController.dispose();
    super.dispose();
  }

  /// The vendor most cart items prefer (only one vendor is expected per PO).
  String get preferredVendorId {
    final counts = <String, int>{};
    for (final i in cart.items) {
      if (i.preferredVendorId.isEmpty) continue;
      counts[i.preferredVendorId] = (counts[i.preferredVendorId] ?? 0) + 1;
    }
    if (counts.isEmpty) return '';
    final best = counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return best.key;
  }

  /// Cart lines whose preferred vendor is a different one than the selected vendor.
  List<PoCartItem> get otherVendorItems {
    final id = selected?.id ?? '';
    return cart.items
        .where((i) => i.preferredVendorId.isNotEmpty && i.preferredVendorId != id)
        .toList();
  }

  void selectVendor(PoVendor v) {
    gstLookupSeq++; // a lookup still running no longer matters
    setState(() {
      applyVendorGst(v);
      gstLookingUp = false;
      gstRegisteredName = '';
      gstNotFound = false;
      selected = v;
      setup = null;
      setupError = null;
      setupLoading = true;
    });
    bloc.add(SelectPoVendorEvent(vendor: v));
  }

  /// The vendor's GSTIN replaces what's typed (kept when the vendor has none) – same as web.
  void applyVendorGst(PoVendor v) {
    if (v.gstin.isNotEmpty) gstController.text = v.gstin;
    final type = PoGst.typeFor(v.gstRegistrationType);
    if (type.isNotEmpty) gstType = type;
  }

  void onGstChanged(String raw) {
    final g = raw.trim().toUpperCase();
    gstLookupSeq++;
    setState(() {
      gstRegisteredName = '';
      gstNotFound = false;
      gstLookingUp = false;
    });
    if (selected != null || !PoGst.isValid(g)) return;
    setState(() => gstLookingUp = true);
    bloc.add(LookupPoGstinEvent(gstin: g, seq: gstLookupSeq));
  }

  String? get gstError {
    final g = gstController.text.trim();
    if (g.isEmpty) return null;
    return PoGst.isValid(g) ? null : 'Not a valid 15-character GSTIN';
  }

  void onStateChanged(BuildContext context, PurchaseOrderState state) {
    if (state is LoadPoVendorsLoadingState) {
      setState(() {
        vendorsLoading = true;
        vendorsError = null;
      });
    } else if (state is LoadPoVendorsSuccessState) {
      setState(() {
        vendors = state.vendors;
        vendorsLoading = false;
      });
      if (selected == null) {
        final pref = preferredVendorId;
        final match = vendors.where((v) => v.id == pref);
        if (match.isNotEmpty) selectVendor(match.first);
      }
    } else if (state is LoadPoVendorsFailedState) {
      setState(() {
        vendorsLoading = false;
        vendorsError = state.message;
      });
    } else if (state is SelectPoVendorSuccessState) {
      if (state.setup.vendor.id != selected?.id) return;
      setState(() {
        setup = state.setup;
        selected = state.setup.vendor;
        applyVendorGst(state.setup.vendor);
        setupLoading = false;
      });
    } else if (state is SelectPoVendorFailedState) {
      if (state.vendorId != selected?.id) return;
      setState(() {
        setupLoading = false;
        setupError = state.message;
      });
    } else if (state is LookupPoGstinDoneState) {
      if (state.seq != gstLookupSeq || selected != null) return;
      final match = state.result.vendor;
      if (match != null) {
        selectVendor(match);
        // keep the number the user typed if the vendor record has none
        if (gstController.text.trim().isEmpty) gstController.text = state.result.gstin;
        AppToast.info(context, 'Vendor found for this GST number: ${match.name}');
      } else {
        setState(() {
          gstLookingUp = false;
          gstRegisteredName = state.result.registeredName;
          gstNotFound = true;
        });
      }
    } else if (state is PlacePurchaseOrderLoadingState) {
      setState(() {
        placing = true;
        savingDraft = state.asDraft;
      });
    } else if (state is PlacePurchaseOrderSuccessState) {
      setState(() => placing = false);
      cart.clear();
      if (state.placed.sent) {
        AppToast.success(context, state.placed.message, title: 'PO placed');
      } else if (state.placed.savedAsDraft) {
        AppToast.success(context, state.placed.message, title: 'Draft saved');
      } else {
        AppToast.warning(context, state.placed.message, title: 'Saved as draft');
      }
      Navigator.pop(context, true);
    } else if (state is PlacePurchaseOrderFailedState) {
      final wasDraft = savingDraft;
      setState(() => placing = false);
      AppToast.error(
        context,
        state.message,
        title: wasDraft ? 'Draft not saved' : 'PO not placed',
      );
    }
  }

  Future<void> pickDate() async {
    final today = DateHelper.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: expectedDelivery,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => expectedDelivery = picked);
  }

  Future<void> pickRefInvoiceDate() async {
    final today = DateHelper.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: refInvoiceDate ?? today,
      firstDate: DateTime(2000),
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => refInvoiceDate = picked);
  }

  /// Save draft: the PO is created on the server (status draft) but not sent to the vendor.
  /// It shows under Purchase Order → Draft and can be placed from its detail screen.
  Future<void> saveDraft() async {
    final s = setup;
    if (s == null) {
      AppToast.warning(context, 'Select a vendor first');
      return;
    }
    final problem = s.problem(AppSession.warehouseId, forDraft: true);
    if (problem != null) {
      AppToast.error(context, problem);
      return;
    }
    if (gstController.text.trim().isEmpty) {
      AppToast.error(context, 'Enter the vendor’s GST Number');
      return;
    }
    bloc.add(
      PlacePurchaseOrderEvent(
        setup: s,
        cart: cart.items,
        expectedDelivery: expectedDelivery,
        gstNumber: gstController.text.trim().toUpperCase(),
        remarks: remarksController.text,
        asDraft: true,
      ),
    );
  }

  Future<void> placeOrder() async {
    final s = setup;
    if (s == null) {
      AppToast.warning(context, 'Select a vendor first');
      return;
    }
    final problem = s.problem(AppSession.warehouseId);
    if (problem != null) {
      AppToast.error(context, problem);
      return;
    }
    if (gstController.text.trim().isEmpty) {
      AppToast.error(context, 'Enter the vendor’s GST Number');
      return;
    }
    final others = otherVendorItems.length;
    final ok = await ConfirmDialog.show(
      context,
      title: 'Place purchase order?',
      message:
          '${cart.count} items · ${Money.format(cart.total)} to ${s.vendor.name}.'
          '${others > 0 ? '\n\n$others item${others == 1 ? '' : 's'} normally come from another vendor.' : ''}',
      confirmLabel: 'Place PO',
      icon: Icons.local_shipping_rounded,
    );
    if (!ok || !mounted) return;
    bloc.add(
      PlacePurchaseOrderEvent(
        setup: s,
        cart: cart.items,
        expectedDelivery: expectedDelivery,
        gstNumber: gstController.text.trim().toUpperCase(),
        remarks: remarksController.text,
      ),
    );
  }

  ///****************************************************
  /// Vendor picker sheet

  Future<void> openVendorPicker() async {
    if (vendorsLoading) return;
    if (vendorsError != null) {
      bloc.add(const LoadPoVendorsEvent(refresh: true));
      return;
    }
    final pref = preferredVendorId;
    final picked = await showModalBottomSheet<PoVendor>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusXl)),
      ),
      builder: (_) => _VendorPickerSheet(
        vendors: vendors,
        preferredId: pref,
        selectedId: selected?.id ?? '',
      ),
    );
    if (picked != null && picked.id != selected?.id) selectVendor(picked);
  }

  ///****************************************************
  /// UI

  @override
  Widget build(BuildContext context) {
    final s = setup;
    final problem = s?.problem(AppSession.warehouseId);
    return BlocListener<PurchaseOrderBloc, PurchaseOrderState>(
      listener: onStateChanged,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              AppHeaderBar(
                title: 'Select vendor',
                subtitle: '${cart.count} items in the draft',
                onBack: placing ? null : () => Navigator.pop(context),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    vendorCard(),
                    AppSpacing.gapSm,
                    gstCard(),
                    if (selected != null && otherVendorItems.isNotEmpty) ...[
                      AppSpacing.gapSm,
                      _Note(
                        color: AppColors.warning,
                        icon: Icons.info_outline_rounded,
                        text:
                            '${otherVendorItems.length} item${otherVendorItems.length == 1 ? '' : 's'} '
                            'normally come from another vendor: '
                            '${otherVendorItems.take(5).map((e) => e.itemCode).join(', ')}'
                            '${otherVendorItems.length > 5 ? '…' : ''}',
                      ),
                    ],
                    if (problem != null) ...[
                      AppSpacing.gapSm,
                      _Note(color: AppColors.error, icon: Icons.block_rounded, text: problem),
                    ],
                    if (s != null) ...[
                      AppSpacing.gapSm,
                      addressCard(s),
                    ],
                    AppSpacing.gapSm,
                    orderCard(),
                  ],
                ),
              ),
              BillBottomBar(
                caption: 'Total',
                amount: cart.total,
                subtitle: cart.total == 0
                    ? '${cart.count} items · no rates entered'
                    : '${cart.count} items · GST ${Money.format(cart.totalTax)}',
                primaryLabel: 'Place PO',
                primaryIcon: Icons.send_rounded,
                primaryLoading: placing && !savingDraft,
                secondaryLabel: 'Save draft',
                secondaryLoading: placing && savingDraft,
                onSecondary: (s == null ||
                        s.problem(AppSession.warehouseId, forDraft: true) != null ||
                        placing ||
                        cart.isEmpty ||
                        gstController.text.trim().isEmpty)
                    ? null
                    : saveDraft,
                onPrimary: (s == null ||
                        problem != null ||
                        placing ||
                        cart.isEmpty ||
                        gstController.text.trim().isEmpty)
                    ? null
                    : placeOrder,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget vendorCard() {
    final v = selected;
    final isPreferred = v != null && v.id == preferredVendorId;
    return BillSectionCard(
      title: 'Vendor',
      icon: Icons.storefront_rounded,
      trailing: CardActionButton(
        label: v == null ? 'Choose' : 'Change',
        icon: Icons.swap_horiz_rounded,
        onTap: placing ? null : openVendorPicker,
      ),
      child: vendorsLoading
          ? const Padding(
              padding: EdgeInsets.all(AppSpacing.sm),
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          : vendorsError != null
          ? _Note(
              color: AppColors.error,
              icon: Icons.cloud_off_rounded,
              text: '$vendorsError – tap Choose to retry',
            )
          : v == null
          ? Text(
              vendors.isEmpty
                  ? 'No vendors are mapped to this store.'
                  : 'No preferred vendor set for these items – choose one.',
              style: const TextStyle(fontSize: 13, color: AppColors.iconDefault),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        v.name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (isPreferred) const _Pill('Preferred', AppColors.success),
                  ],
                ),
                const SizedBox(height: 4),
                _kv('Code', v.code),
                if (setupLoading)
                  const Padding(
                    padding: EdgeInsets.only(top: AppSpacing.xs),
                    child: LinearProgressIndicator(color: AppColors.primary),
                  )
                else if (setupError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: _Note(
                      color: AppColors.error,
                      icon: Icons.error_outline_rounded,
                      text: '$setupError – tap Change to retry',
                    ),
                  )
                else if (setup != null)
                  _kv(
                    'Supplier warehouse',
                    switch (setup!.warehouseStatus) {
                      SupplierWarehouseStatus.resolved => setup!.supplierWarehouseLabel,
                      SupplierWarehouseStatus.none => 'None (external vendor)',
                      SupplierWarehouseStatus.ambiguous => 'Ambiguous',
                    },
                  ),
              ],
            ),
    );
  }

  Widget gstCard() {
    final error = gstError;
    return BillSectionCard(
      title: 'GST details',
      icon: Icons.verified_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel(label: 'GST Number', isRequired: true),
          const SizedBox(height: 6),
          TextField(
            controller: gstController,
            enabled: !placing,
            maxLength: 15,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [
              AppInputFormatters.alphaNumeric,
              AppInputFormatters.upperCase,
            ],
            style: AppInputDecoration.inputText,
            decoration: AppInputDecoration.build(
              hint: 'GSTIN',
              counterText: '',
              errorText: error,
              suffix: gstLookingUp
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                      ),
                    )
                  : null,
            ),
            onChanged: onGstChanged,
          ),
          if (selected == null && gstNotFound) ...[
            const SizedBox(height: 4),
            Text(
              gstRegisteredName.isNotEmpty
                  ? '$gstRegisteredName – not in your vendor list. Add it as a vendor in Party.'
                  : 'No vendor found for this GST number.',
              style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
            ),
          ] else if (selected == null) ...[
            const SizedBox(height: 4),
            const Text(
              'Type the vendor’s GSTIN to find the vendor, or choose one above.',
              style: TextStyle(fontSize: 12, color: AppColors.iconDefault),
            ),
          ],
          AppSpacing.gapSm,
          AppDropdownField<String>(
            label: 'GST Type',
            hint: 'Type',
            value: gstType.isEmpty ? null : gstType,
            enabled: !placing,
            options: PoGst.typeOptions
                .map((t) => DropdownOption<String>(value: t, label: t))
                .toList(),
            onChanged: (v) => setState(() => gstType = v ?? ''),
          ),
        ],
      ),
    );
  }

  Widget addressCard(PoVendorSetup s) {
    return BillSectionCard(
      title: 'Addresses',
      icon: Icons.location_on_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _address('Pay To', s.payTo),
          AppSpacing.gapXs,
          _address('Ship To', s.shipTo),
        ],
      ),
    );
  }

  Widget orderCard() {
    return BillSectionCard(
      title: 'Document details',
      icon: Icons.event_note_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _dateField(
                  label: 'Document Date',
                  isRequired: true,
                  value: documentDate,
                  onTap: null, // always today, as on web
                ),
              ),
              AppSpacing.gapSm,
              Expanded(
                child: _dateField(
                  label: 'Due Date',
                  isRequired: true,
                  value: expectedDelivery,
                  onTap: placing ? null : pickDate,
                ),
              ),
            ],
          ),
          AppSpacing.gapSm,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel(label: 'Ref. Invoice No.'),
                    const SizedBox(height: 6),
                    TextField(
                      controller: refInvoiceController,
                      enabled: !placing,
                      style: AppInputDecoration.inputText,
                      decoration: AppInputDecoration.build(hint: 'Invoice No.'),
                    ),
                  ],
                ),
              ),
              AppSpacing.gapSm,
              Expanded(
                child: _dateField(
                  label: 'Ref. Invoice Date',
                  value: refInvoiceDate,
                  onTap: placing ? null : pickRefInvoiceDate,
                  onClear: refInvoiceDate == null || placing
                      ? null
                      : () => setState(() => refInvoiceDate = null),
                ),
              ),
            ],
          ),
          AppSpacing.gapSm,
          const FieldLabel(label: 'Remarks'),
          const SizedBox(height: 6),
          TextField(
            controller: remarksController,
            enabled: !placing,
            maxLines: 2,
            style: AppInputDecoration.inputText,
            decoration: AppInputDecoration.build(hint: 'Enter your remarks here…'),
          ),
        ],
      ),
    );
  }

  /// Label + tappable date box. [onTap] null = read-only (greyed).
  Widget _dateField({
    required String label,
    required DateTime? value,
    required VoidCallback? onTap,
    bool isRequired = false,
    VoidCallback? onClear,
  }) {
    final locked = onTap == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label: label, isRequired: isRequired),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: InputDecorator(
            decoration: AppInputDecoration.build(
              locked: locked,
              suffix: onClear != null
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: onClear,
                    )
                  : const Icon(Icons.calendar_today_rounded, size: 18),
            ),
            child: Text(
              value == null ? 'Date' : DateHelper.format(value),
              style: TextStyle(
                fontSize: 14,
                color: value == null
                    ? AppColors.inputHint
                    : (locked ? AppColors.iconDefault : AppColors.inputText),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _kv(String k, String v) => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$k: ',
            style: const TextStyle(color: AppColors.iconDefault),
          ),
          TextSpan(
            text: v,
            style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          ),
        ],
      ),
      style: const TextStyle(fontSize: 13),
    ),
  );

  Widget _address(String label, PartyAddressModel? a) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
      ),
      Text(
        a == null ? 'Missing – add it in Party' : a.fullAddress,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: a == null ? AppColors.error : AppColors.textPrimary,
        ),
      ),
    ],
  );
}

class _Note extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String text;

  const _Note({required this.color, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          AppSpacing.gapXs,
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  const _Pill(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

/// Searchable list of this store's vendors; the preferred one is pinned on top.
class _VendorPickerSheet extends StatefulWidget {
  final List<PoVendor> vendors;
  final String preferredId;
  final String selectedId;

  const _VendorPickerSheet({
    required this.vendors,
    required this.preferredId,
    required this.selectedId,
  });

  @override
  State<_VendorPickerSheet> createState() => _VendorPickerSheetState();
}

class _VendorPickerSheetState extends State<_VendorPickerSheet> {
  final TextEditingController search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  List<PoVendor> get visible {
    final q = search.text.trim().toLowerCase();
    final list = widget.vendors.where((v) {
      if (q.isEmpty) return true;
      return v.name.toLowerCase().contains(q) ||
          v.code.toLowerCase().contains(q) ||
          v.gstin.toLowerCase().contains(q);
    }).toList();
    list.sort((a, b) {
      if (a.id == widget.preferredId) return -1;
      if (b.id == widget.preferredId) return 1;
      return 0;
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final list = visible;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            const BottomSheetHeader(title: 'Choose vendor'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: AppSearchField(
                controller: search,
                hint: 'Search vendor name, code, GSTIN',
                onChanged: (_) => setState(() {}),
                onClear: () => setState(search.clear),
              ),
            ),
            AppSpacing.gapXs,
            Expanded(
              child: list.isEmpty
                  ? const Center(
                      child: Text(
                        'No vendors found',
                        style: TextStyle(color: AppColors.iconDefault),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.xs,
                        AppSpacing.md,
                        AppSpacing.lg,
                      ),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.divider),
                      itemBuilder: (context, i) {
                        final v = list[i];
                        final isSelected = v.id == widget.selectedId;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          onTap: () => Navigator.pop(context, v),
                          title: Text(
                            v.name,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                          subtitle: Text(
                            [v.code, v.gstin].where((e) => e.isNotEmpty).join(' · '),
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (v.id == widget.preferredId)
                                const _Pill('Preferred', AppColors.success),
                              if (isSelected)
                                const Padding(
                                  padding: EdgeInsets.only(left: 6),
                                  child: Icon(Icons.check_circle_rounded, color: AppColors.primary),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
