import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/grn/grn_bloc/grn_bloc.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/billing/bill_bottom_bar.dart';
import 'package:pos_billing/components/billing/bill_section_card.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/confirm_dialog.dart';
import 'package:pos_billing/components/grn/grn_line_sheet.dart';
import 'package:pos_billing/components/grn/grn_pick_sheets.dart';
import 'package:pos_billing/components/text_field_components/field_label.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/date_helper.dart';
import 'package:pos_billing/helper/input_decorations.dart';
import 'package:pos_billing/models/grn/grn_models.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';
import 'package:pos_billing/repository/grn_repository.dart';
import 'package:pos_billing/ui/grn/grn_detail_screen.dart';

/// New goods receipt – against a purchase order (lines prefilled with what is still open) or
/// without one (vendor + searched products). Pops with the [GrnSaveResult] once saved.
class GrnCreateScreen extends StatefulWidget {
  final GrnMode mode;
  final List<PurchaseOrderModel> receivablePos;
  final String initialPoId; // opened from a PO's "Receive goods" – the PO is fixed

  const GrnCreateScreen({
    super.key,
    required this.mode,
    this.receivablePos = const [],
    this.initialPoId = '',
  });

  @override
  State<GrnCreateScreen> createState() => _GrnCreateScreenState();
}

class _GrnCreateScreenState extends State<GrnCreateScreen> {
  late GrnBloc bloc;

  GrnStoreContext? store;
  final TextEditingController deliveryCtrl = TextEditingController();
  final TextEditingController remarksCtrl = TextEditingController();
  List<GrnReceiveRow> rows = [];
  bool saving = false;

  // against a PO
  PurchaseOrderModel? po;
  bool poLoading = false;
  String? poError;
  GrnModel? pendingDraft;

  // standalone
  PoVendor? vendor;
  bool? sameState;
  bool addingProduct = false;

  bool get fromPo => widget.mode == GrnMode.purchaseOrder;
  bool get poLocked => widget.initialPoId.isNotEmpty;

  @override
  void initState() {
    super.initState();
    bloc = BlocProvider.of<GrnBloc>(context);
    bloc.add(const LoadGrnStoreEvent());
    if (fromPo && widget.initialPoId.isNotEmpty) {
      loadPo(widget.initialPoId);
    } else if (fromPo && widget.receivablePos.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => pickPo());
    } else if (!fromPo) {
      WidgetsBinding.instance.addPostFrameCallback((_) => pickVendor());
    }
  }

  @override
  void dispose() {
    deliveryCtrl.dispose();
    remarksCtrl.dispose();
    super.dispose();
  }

  void loadPo(String id) {
    setState(() {
      poLoading = true;
      poError = null;
      pendingDraft = null;
      rows = [];
    });
    bloc.add(LoadGrnPoEvent(poId: id));
  }

  void onStateChanged(BuildContext context, GrnState state) {
    if (state is LoadGrnStoreSuccessState) {
      setState(() => store = state.store);
    } else if (state is LoadGrnPoLoadingState) {
      setState(() => poLoading = true);
    } else if (state is LoadGrnPoSuccessState) {
      setState(() {
        poLoading = false;
        po = state.source.order;
        pendingDraft = state.source.pendingDraft;
        rows = state.source.rows;
      });
    } else if (state is LoadGrnPoFailedState) {
      setState(() {
        poLoading = false;
        poError = state.message;
      });
    } else if (state is SelectGrnVendorSuccessState) {
      setState(() {
        vendor = state.vendor;
        sameState = state.sameState;
      });
    } else if (state is AddGrnProductLoadingState) {
      setState(() => addingProduct = true);
    } else if (state is AddGrnProductSuccessState) {
      setState(() {
        addingProduct = false;
        rows = [...rows, state.row];
      });
      editRow(state.row);
    } else if (state is AddGrnProductFailedState) {
      setState(() => addingProduct = false);
      AppToast.error(context, state.message);
    } else if (state is SaveGrnLoadingState) {
      setState(() => saving = true);
    } else if (state is SaveGrnSuccessState) {
      setState(() => saving = false);
      final r = state.result;
      AppToast.success(
        context,
        'Goods receipt ${r.prNumber} created',
      );
      if (r.warnings.isNotEmpty) {
        AppToast.warning(context, r.warnings.join('\n'), title: 'Please check');
      }
      Navigator.pop(context, r);
    } else if (state is SaveGrnFailedState) {
      setState(() => saving = false);
      AppToast.error(context, state.message);
    }
  }

  ///****************************************************
  /// Pickers

  Future<void> pickPo() async {
    if (poLocked) return;
    final picked = await GrnPoPickerSheet.show(
      context,
      orders: widget.receivablePos,
      selectedId: po?.id ?? '',
    );
    if (picked == null || !mounted || picked.id == po?.id) return;
    if (rows.isNotEmpty && !await confirmDiscard('Switch purchase order?')) return;
    setState(() => po = picked);
    loadPo(picked.id);
  }

  Future<void> pickVendor() async {
    final picked = await GrnVendorPickerSheet.show(context, selectedId: vendor?.id ?? '');
    if (picked == null || !mounted) return;
    setState(() => vendor = picked);
    bloc.add(SelectGrnVendorEvent(vendor: picked, rows: rows));
  }

  Future<void> addProduct() async {
    if (vendor == null) {
      AppToast.warning(context, 'Choose the vendor first');
      pickVendor();
      return;
    }
    final picked = await GrnProductSearchSheet.show(
      context,
      addedIds: rows.map((r) => r.itemId).toSet(),
    );
    if (picked == null || !mounted) return;
    bloc.add(AddGrnProductEvent(item: picked, sameState: sameState));
  }

  Future<bool> confirmDiscard(String title) => ConfirmDialog.show(
    context,
    title: title,
    message: 'The items and batch details entered so far will be cleared.',
    confirmLabel: 'Discard',
    cancelLabel: 'Keep',
    isDestructive: true,
    icon: Icons.delete_sweep_outlined,
  );

  ///****************************************************
  /// Rows

  /// What is still open on the row's PO line after the OTHER rows of that line.
  double? openQtyFor(GrnReceiveRow r) {
    final cap = r.lineRemaining;
    if (cap == null) return null;
    final others = rows
        .where((x) => x.lineId == r.lineId && x.key != r.key)
        .fold<double>(0, (s, x) => s + x.receiveQty);
    final open = cap - others;
    return open < 0 ? 0 : BillingCalc.round4(open);
  }

  Future<void> editRow(GrnReceiveRow r) async {
    final s = store;
    if (s == null) {
      AppToast.warning(context, 'Still loading store details – try again in a moment');
      return;
    }
    final sameLine = rows.where((x) => x.lineId == r.lineId).length;
    final result = await GrnLineSheet.show(
      context,
      row: r,
      store: s,
      canRemove: r.standalone || sameLine > 1,
      openQty: openQtyFor(r),
    );
    if (result == null || !mounted) return;
    final i = rows.indexWhere((x) => x.key == r.key);
    if (i < 0) return;
    switch (result.action) {
      case GrnLineAction.save:
        setState(() => rows[i] = result.row);
      case GrnLineAction.remove:
        setState(() => rows.removeAt(i));
      case GrnLineAction.split:
        rows[i] = result.row;
        final next = result.row.copy(key: GrnRepository.newKey(), blankBatch: true);
        final open = openQtyFor(next);
        next.receiveQty = open == null ? 1 : open;
        setState(() => rows.insert(i + 1, next));
        await editRow(next);
    }
  }

  double get total => rows.fold(0, (s, r) => s + r.lineTotal);
  int get receivingCount => rows.where((r) => r.receiveQty > 0).length;
  int get missingBatchCount => rows.where((r) => r.needsBatch).length;

  Future<void> save() async {
    FocusScope.of(context).unfocus();
    if (fromPo && po == null) {
      AppToast.warning(context, 'Choose the purchase order first');
      return;
    }
    if (!fromPo && vendor == null) {
      AppToast.warning(context, 'Choose the vendor the goods came from');
      return;
    }
    if (rows.isEmpty) {
      AppToast.warning(context, fromPo ? 'Nothing left to receive on this PO' : 'Add the products that arrived');
      return;
    }
    if (missingBatchCount > 0) {
      AppToast.warning(
        context,
        'Enter the batch number and expiry for $missingBatchCount item${missingBatchCount == 1 ? '' : 's'}',
      );
      final first = rows.firstWhere((r) => r.needsBatch);
      editRow(first);
      return;
    }
    final shortage = rows.fold<double>(0, (s, r) => s + r.shortageQty);
    final ok = await ConfirmDialog.show(
      context,
      title: 'Save goods receipt?',
      message:
          '$receivingCount item${receivingCount == 1 ? '' : 's'} (${Money.format(total)}) will be '
          'added to stock'
          '${shortage > 0 ? ', and ${formatQty(shortage)} shortage / damaged units put on a draft purchase return' : ''}'
          '. This can’t be undone from the app.',
      confirmLabel: 'Save GRN',
      icon: Icons.move_to_inbox_rounded,
    );
    if (!ok || !mounted) return;
    bloc.add(
      SaveGrnEvent(
        mode: widget.mode,
        rows: rows,
        poId: po?.id ?? '',
        vendorId: vendor?.id ?? '',
        vendorDeliveryNumber: deliveryCtrl.text,
        remarks: remarksCtrl.text,
      ),
    );
  }

  Future<void> openPendingDraft(GrnModel draft) async {
    await Navigator.pushReplacement(
      context,
      SlidePageRoute(
        page: BlocProvider(
          create: (context) => GrnBloc(),
          child: GrnDetailScreen(id: draft.id),
        ),
      ),
    );
  }

  Future<void> onBack() async {
    if (saving) return;
    if (rows.isNotEmpty && !await confirmDiscard('Discard this GRN?')) return;
    if (mounted) Navigator.pop(context);
  }

  ///****************************************************
  /// Build

  @override
  Widget build(BuildContext context) {
    return BlocListener<GrnBloc, GrnState>(
      listener: onStateChanged,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) onBack();
        },
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: Scaffold(
            backgroundColor: AppColors.background,
            body: Column(
              children: [
                AppHeaderBar(
                  title: 'New GRN',
                  subtitle: fromPo ? 'Against a purchase order' : 'Without a purchase order',
                  onBack: onBack,
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      fromPo ? poCard() : vendorCard(),
                      AppSpacing.gapSm,
                      if (pendingDraft != null)
                        draftNotice(pendingDraft!)
                      else ...[
                        itemsCard(),
                        AppSpacing.gapSm,
                        detailsCard(),
                      ],
                      AppSpacing.gapLg,
                    ],
                  ),
                ),
                if (pendingDraft == null)
                  BillBottomBar(
                    caption: 'Total',
                    amount: total,
                    subtitle: rows.isEmpty
                        ? 'No items'
                        : '$receivingCount item${receivingCount == 1 ? '' : 's'}'
                              '${missingBatchCount > 0 ? ' · $missingBatchCount need batch' : ''}',
                    primaryLabel: 'Save GRN',
                    primaryIcon: Icons.check_rounded,
                    primaryLoading: saving,
                    onPrimary: saving || rows.isEmpty ? null : save,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget poCard() {
    final o = po;
    return BillSectionCard(
      title: 'Purchase order',
      icon: Icons.local_shipping_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PickerField(
            value: o == null ? null : (o.poNumber.isEmpty ? 'Purchase order' : o.poNumber),
            hint: widget.receivablePos.isEmpty && !poLocked
                ? 'No purchase orders waiting for goods'
                : 'Choose purchase order',
            locked: poLocked,
            onTap: poLocked ? null : pickPo,
          ),
          if (o != null && o.vendorName.isNotEmpty) ...[
            AppSpacing.gapXs,
            _kv('Vendor', o.vendorName),
            _kv('PO date', DateHelper.format(o.orderDate ?? o.created)),
          ],
          if (poError != null) ...[
            AppSpacing.gapXs,
            Text(poError!, style: const TextStyle(fontSize: 12, color: AppColors.error)),
            TextButton(
              onPressed: o == null ? null : () => loadPo(o.id),
              child: const Text('Try again'),
            ),
          ],
        ],
      ),
    );
  }

  Widget vendorCard() {
    return BillSectionCard(
      title: 'Vendor',
      icon: Icons.storefront_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PickerField(
            value: vendor?.name,
            hint: 'Choose vendor',
            onTap: pickVendor,
          ),
          if (vendor != null && vendor!.gstin.isNotEmpty) ...[
            AppSpacing.gapXs,
            _kv('GSTIN', vendor!.gstin),
          ],
        ],
      ),
    );
  }

  Widget draftNotice(GrnModel draft) {
    return BillSectionCard(
      title: 'Already drafted',
      icon: Icons.info_outline_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'This purchase order already has a draft goods receipt '
            '${draft.prNumber.isEmpty ? '' : '(${draft.prNumber}) '}made from the supplier’s '
            'sales invoice, with its batches and prices. Confirm that draft instead of '
            'receiving the order again.',
            style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
          ),
          AppSpacing.gapSm,
          AppPrimaryButton(
            label: 'Open draft GRN',
            icon: Icons.open_in_new_rounded,
            onPressed: () => openPendingDraft(draft),
          ),
        ],
      ),
    );
  }

  Widget itemsCard() {
    Widget content;
    if (fromPo && poLoading) {
      content = const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    } else if (fromPo && po == null) {
      content = const _Hint('Choose a purchase order to see its items.');
    } else if (fromPo && poError != null) {
      content = const _Hint('Couldn’t load the items – try again above.');
    } else if (fromPo && rows.isEmpty) {
      content = const _Hint('Everything on this purchase order has already been received.');
    } else if (!fromPo && rows.isEmpty) {
      content = const _Hint('Add the products that arrived.');
    } else {
      final lineCount = <String, int>{};
      for (final r in rows) {
        lineCount[r.lineId] = (lineCount[r.lineId] ?? 0) + 1;
      }
      final seen = <String, int>{};
      final labels = [
        for (final r in rows)
          (lineCount[r.lineId] ?? 1) > 1
              ? 'Batch ${seen[r.lineId] = (seen[r.lineId] ?? 0) + 1}'
              : null,
      ];
      content = Column(
        children: [
          for (int i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: AppSpacing.md, color: AppColors.divider),
            _RowTile(
              row: rows[i],
              batchLabel: labels[i],
              onTap: () => editRow(rows[i]),
            ),
          ],
        ],
      );
    }
    return BillSectionCard(
      title: 'Items',
      subtitle: rows.isEmpty ? null : 'Tap an item to enter batch, expiry and prices',
      icon: Icons.inventory_2_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          content,
          if (!fromPo) ...[
            AppSpacing.gapSm,
            OutlinedButton.icon(
              onPressed: addingProduct ? null : addProduct,
              icon: addingProduct
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                    )
                  : const Icon(Icons.add_rounded, color: AppColors.primary),
              label: const Text('Add product', style: TextStyle(color: AppColors.primary)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget detailsCard() {
    return BillSectionCard(
      title: 'Receipt details',
      icon: Icons.receipt_long_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _kv('Receipt date', DateHelper.format(DateTime.now())),
          AppSpacing.gapSm,
          const FieldLabel(label: 'Vendor delivery / invoice no.'),
          const SizedBox(height: 6),
          TextField(
            controller: deliveryCtrl,
            textCapitalization: TextCapitalization.characters,
            style: AppInputDecoration.inputText,
            decoration: AppInputDecoration.build(hint: 'Optional'),
          ),
          AppSpacing.gapSm,
          const FieldLabel(label: 'Remarks'),
          const SizedBox(height: 6),
          TextField(
            controller: remarksCtrl,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            style: AppInputDecoration.inputText,
            decoration: AppInputDecoration.build(hint: 'Optional'),
          ),
        ],
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(k, style: const TextStyle(fontSize: 13, color: AppColors.iconDefault)),
        ),
        Expanded(
          child: Text(
            v,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );
}

/// One batch line: item, qty, batch / expiry (or "needs batch"), amount.
class _RowTile extends StatelessWidget {
  final GrnReceiveRow row;
  final String? batchLabel;
  final VoidCallback onTap;

  const _RowTile({required this.row, required this.onTap, this.batchLabel});

  @override
  Widget build(BuildContext context) {
    final skipped = row.receiveQty <= 0;
    final missing = row.needsBatch;
    final batchText = row.batchNumber.trim().isEmpty
        ? null
        : 'Batch ${row.batchNumber.trim()}'
              '${row.expiryDate == null ? '' : ' · Exp ${BillDateFormat.expiry(row.expiryDate)}'}';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [
                      if (row.itemCode.isNotEmpty) row.itemCode,
                      row.itemName,
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: skipped ? AppColors.iconDefault : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (batchLabel != null) batchLabel!,
                      '${formatQty(row.receiveQty)} ${row.uomName}'.trim(),
                      if (row.lineRemaining != null) 'of ${formatQty(row.lineRemaining)} open',
                      if (row.shortageQty > 0) '${formatQty(row.shortageQty)} short',
                    ].join(' · '),
                    style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
                  ),
                  const SizedBox(height: 4),
                  if (skipped)
                    const _Tag('Not receiving', AppColors.iconDefault)
                  else if (missing)
                    const _Tag('Add batch & expiry', AppColors.error)
                  else if (batchText != null)
                    _Tag(batchText, AppColors.success),
                ],
              ),
            ),
            AppSpacing.gapXs,
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  Money.format(row.lineTotal),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                const Icon(Icons.edit_outlined, size: 16, color: AppColors.primary),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final Color color;
  const _Tag(this.text, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color),
    ),
  );
}

class _Hint extends StatelessWidget {
  final String text;
  const _Hint(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
    child: Text(text, style: const TextStyle(fontSize: 13, color: AppColors.iconDefault)),
  );
}

/// A tappable "select" box: [ PO-00045            ▾ ].
class _PickerField extends StatelessWidget {
  final String? value;
  final String hint;
  final bool locked;
  final VoidCallback? onTap;

  const _PickerField({required this.value, required this.hint, this.onTap, this.locked = false});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InputDecorator(
        decoration: AppInputDecoration.build(
          locked: locked,
          suffix: Icon(
            locked ? Icons.lock_outline_rounded : Icons.keyboard_arrow_down_rounded,
            color: AppColors.inputSuffixIcon,
          ),
        ),
        child: Text(
          value ?? hint,
          style: TextStyle(
            fontSize: 14,
            fontWeight: value == null ? FontWeight.w500 : FontWeight.w700,
            color: value == null ? AppColors.inputHint : AppColors.inputText,
          ),
        ),
      ),
    );
  }
}
