import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/return_bill/return_bill_bloc/return_bill_bloc.dart';
import 'package:pos_billing/components/animation_components/animated_entry.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/billing/bill_bottom_bar.dart';
import 'package:pos_billing/components/billing/bill_picker_sheet.dart';
import 'package:pos_billing/components/billing/bill_section_card.dart';
import 'package:pos_billing/components/billing/billing_list_skeleton.dart';
import 'package:pos_billing/components/billing/info_grid.dart';
import 'package:pos_billing/components/billing/payment_sheet.dart';
import 'package:pos_billing/components/billing/qty_stepper.dart';
import 'package:pos_billing/components/common/confirm_dialog.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/bill_row.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';
import 'package:pos_billing/models/return_bill/credit_note_model.dart';

/// New return against a completed bill (POST /pos/credit-notes).
///
///  1. pick the bill (only completed bills without a return)
///  2. choose quantities – defaults to a full return, reduce for a partial one
///  3. reason → refund sheet (split across modes, must equal the refund total)
///
/// Returned stock goes back into the location it was sold from.
///
///   BlocProvider(create: (_) => ReturnBillBloc(), child: const NewReturnScreen())
class NewReturnScreen extends StatefulWidget {
  final String? initialSaleId;

  const NewReturnScreen({super.key, this.initialSaleId});

  @override
  State<NewReturnScreen> createState() => _NewReturnScreenState();
}

class _NewReturnScreenState extends State<NewReturnScreen> {
  static const List<String> quickReasons = [
    'Expired',
    'Damaged',
    'Wrong item',
    'Prescription changed',
    'Customer request',
    'Excess quantity',
  ];

  late ReturnBillBloc returnBillBloc;

  SaleDetailModel? bill;
  final List<ReturnRow> rows = [];
  bool loadingBill = false;
  String? loadError;

  final TextEditingController reasonController = TextEditingController();
  final TextEditingController remarksController = TextEditingController();
  bool showReasonError = false;

  bool submitting = false;
  bool refundSheetOpen = false;
  CreateReturnBillSuccessState? created;
  Completer<bool>? submitCompleter;

  ReturnTotals get totals => ReturnTotals.compute(
    rows,
    saleInvoiceDiscount: bill?.invoiceDiscount ?? 0,
    billNetTotal: bill?.linesTotal ?? 0,
  );

  List<ReturnRow> get selectedRows => rows.where((r) => r.isSelected).toList();

  @override
  void initState() {
    super.initState();
    returnBillBloc = BlocProvider.of<ReturnBillBloc>(context);
    if (widget.initialSaleId != null) loadBill(widget.initialSaleId!);
  }

  @override
  void dispose() {
    reasonController.dispose();
    remarksController.dispose();
    super.dispose();
  }

  void loadBill(String saleId) =>
      returnBillBloc.add(LoadBillForReturnEvent(saleId: saleId));

  Future<void> pickBill() async {
    final picked = await BillPickerSheet.show(context);
    if (picked != null && mounted) loadBill(picked.id);
  }

  ///****************************************************
  /// Bloc listener

  void onStateChanged(BuildContext context, ReturnBillState state) {
    if (state is LoadBillForReturnLoadingState) {
      setState(() {
        loadingBill = true;
        loadError = null;
      });
    } else if (state is LoadBillForReturnSuccessState) {
      setState(() {
        bill = state.detail;
        rows
          ..clear()
          ..addAll(state.detail.paidLines.map(ReturnRow.fromSaleLine));
        loadingBill = false;
      });
    } else if (state is LoadBillForReturnFailedState) {
      setState(() {
        loadingBill = false;
        loadError = bill == null ? state.message : null;
      });
      AppToast.error(context, state.message, title: "Can't return this bill");
    } else if (state is CreateReturnBillLoadingState) {
      setState(() => submitting = true);
    } else if (state is CreateReturnBillSuccessState) {
      created = state;
      submitCompleter?.complete(true);
      submitCompleter = null;
      // with the refund sheet open, leave once it has closed (see confirm)
      if (!refundSheetOpen) finish();
    } else if (state is CreateReturnBillFailedState) {
      submitCompleter?.complete(false);
      submitCompleter = null;
      setState(() => submitting = false);
      AppToast.error(context, state.message, title: 'Return not saved');
    }
  }

  ///****************************************************
  /// Actions

  void setAll(bool full) {
    setState(() {
      for (final r in rows) {
        r.returnQty = full ? r.billedQty : 0.0;
        r.freeQty = 0;
      }
    });
  }

  Future<void> confirm() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final b = bill;
    if (b == null) {
      AppToast.error(context, 'Select the bill to return first');
      return;
    }
    final selected = selectedRows;
    if (selected.isEmpty) {
      AppToast.error(
        context,
        'Set a return quantity for at least one item',
        title: 'Nothing to return',
      );
      return;
    }
    if (selected.any((r) => r.locationId.isEmpty || r.posSaleLineId.isEmpty)) {
      AppToast.error(
        context,
        'An item has no stock location on the original bill, so it can\'t be returned here.',
      );
      return;
    }
    if (reasonController.text.trim().isEmpty) {
      setState(() => showReasonError = true);
      AppToast.error(
        context,
        'Enter a reason for the return',
        title: 'Reason required',
      );
      return;
    }

    final total = totals.total;
    if (total <= 0) {
      // free-quantity-only return – nothing to pay back
      final ok = await ConfirmDialog.show(
        context,
        title: 'Return without refund?',
        message:
            'The refund for these items is ₹0. The stock will be taken back without paying anything.',
        confirmLabel: 'Confirm return',
        icon: Icons.assignment_return_rounded,
      );
      if (ok) submit(const []);
      return;
    }
    if (!mounted) return;
    refundSheetOpen = true;
    final ok = await PaymentSheet.show(
      context,
      total: total,
      isRefund: true,
      onSubmit: submit,
    );
    refundSheetOpen = false;
    if (ok == true && created != null) finish();
  }

  void finish() {
    final c = created;
    if (c == null || !mounted) return;
    HapticFeedback.mediumImpact();
    AppToast.success(
      context,
      'Refund ${Money.format(c.totalAmount > 0 ? c.totalAmount : totals.total)} recorded.',
      title: 'Return ${c.pcnNumber} created',
    );
    Navigator.pop(context, true);
  }

  Future<bool> submit(List<PaymentEntry> refunds) {
    final b = bill;
    if (b == null) return Future.value(false);
    final reason = reasonController.text.trim();
    final remarks = remarksController.text.trim();
    final completer = Completer<bool>();
    submitCompleter = completer;
    returnBillBloc.add(
      CreateReturnBillEvent(
        body: {
          'pos_sale_id': b.sale.id,
          'reason': reason,
          'remarks': remarks.isEmpty ? null : remarks,
          // one reason for the whole return – sent on every line (the backend requires it per line)
          'lines': rows
              .where((r) => r.canSubmit)
              .map((r) => r.toLineJson(reason))
              .toList(),
          'refunds': refunds
              .map((p) => p.toJson(withReference: false))
              .toList(),
        },
      ),
    );
    return completer.future;
  }

  ///****************************************************
  /// UI

  @override
  Widget build(BuildContext context) {
    final t = totals;
    final b = bill;
    return BlocListener<ReturnBillBloc, ReturnBillState>(
      listener: onStateChanged,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              AppHeaderBar(
                title: 'New return',
                subtitle: b == null
                    ? 'Select the bill to return'
                    : 'Against ${b.sale.invoiceNumber}',
                onBack: () => Navigator.pop(context, false),
              ),
              Expanded(child: body()),
            ],
          ),
          bottomNavigationBar: b == null
              ? null
              : BillBottomBar(
                  caption: 'Refund',
                  amount: t.total,
                  amountColor: AppColors.error,
                  subtitle: selectedRows.isEmpty
                      ? 'No items selected'
                      : '${selectedRows.length} ${selectedRows.length == 1 ? 'item' : 'items'} · ${Money.qty(t.itemCount)} qty',
                  primaryLabel: 'Confirm return',
                  primaryIcon: Icons.assignment_return_rounded,
                  primaryLoading: submitting,
                  onPrimary: selectedRows.isEmpty ? null : confirm,
                ),
        ),
      ),
    );
  }

  Widget body() {
    final b = bill;
    if (loadingBill && b == null) return const BillingFormSkeleton();
    final t = totals;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        AnimatedEntry(
          duration: const Duration(milliseconds: 450),
          child: billCard(),
        ),
        if (b != null) ...[
          AppSpacing.gapSm,
          AnimatedEntry(
            key: ValueKey('items-${b.sale.id}'),
            delay: const Duration(milliseconds: 80),
            duration: const Duration(milliseconds: 450),
            child: itemsCard(),
          ),
          AppSpacing.gapSm,
          AnimatedEntry(
            key: ValueKey('reason-${b.sale.id}'),
            delay: const Duration(milliseconds: 160),
            duration: const Duration(milliseconds: 450),
            child: reasonCard(),
          ),
          AppSpacing.gapSm,
          AnimatedEntry(
            key: ValueKey('summary-${b.sale.id}'),
            delay: const Duration(milliseconds: 240),
            duration: const Duration(milliseconds: 450),
            child: BillSectionCard(
              title: 'Refund summary',
              icon: Icons.summarize_rounded,
              child: Column(
                children: [
                  SummaryRow(
                    label: 'Items value',
                    value: Money.format(t.subtotal),
                  ),
                  if (t.lineDiscount > 0)
                    SummaryRow(
                      label: 'Item discounts',
                      value: '− ${Money.format(t.lineDiscount)}',
                      valueColor: AppColors.success,
                    ),
                  if (t.invoiceDiscount > 0)
                    SummaryRow(
                      label: 'Invoice discount share',
                      value: '− ${Money.format(t.invoiceDiscount)}',
                      valueColor: AppColors.success,
                    ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.xxs),
                    child: Divider(height: 1, color: AppColors.divider),
                  ),
                  SummaryRow(
                    label: 'Refund total',
                    value: Money.format(t.total),
                    emphasis: true,
                    valueColor: AppColors.error,
                  ),
                  const SizedBox(height: 2),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Rounded to the nearest rupee, same as the bill',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.inputHint,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget billCard() {
    final b = bill;
    return BillSectionCard(
      title: 'Original bill',
      icon: Icons.receipt_long_rounded,
      trailing: b == null
          ? null
          : CardActionButton(
              label: 'Change',
              onTap: submitting ? null : pickBill,
            ),
      child: b == null
          ? _SelectBillPrompt(
              onTap: pickBill,
              error: loadError,
              loading: loadingBill,
            )
          : Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.accentLight,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.sale.invoiceNumber,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.accentDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          b.sale.displayCustomer,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${BillDateFormat.dateTime(b.sale.created)}  ·  ${b.paymentSummary.isEmpty ? '—' : b.paymentSummary}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.iconDefault,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'Billed',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.iconDefault,
                        ),
                      ),
                      Text(
                        Money.format(b.sale.totalAmount),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Widget itemsCard() {
    final allFull =
        rows.isNotEmpty && rows.every((r) => r.returnQty == r.billedQty);
    return BillSectionCard(
      title: 'Items to return',
      subtitle: 'Full return by default – reduce for a partial return',
      icon: Icons.inventory_2_rounded,
      trailing: CardActionButton(
        label: allFull ? 'Clear all' : 'Return all',
        onTap: submitting ? null : () => setAll(!allFull),
      ),
      child: Column(
        children: [
          for (int i = 0; i < rows.length; i++) ...[
            if (i > 0) AppSpacing.gapXs,
            _ReturnRowTile(
              row: rows[i],
              enabled: !submitting,
              onQty: (v) => setState(() => rows[i].returnQty = v),
              onFreeQty: (v) => setState(() => rows[i].freeQty = v),
              onDetails: () => showRowDetails(rows[i]),
            ),
          ],
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Text(
                'This bill has no returnable items',
                style: TextStyle(color: AppColors.iconDefault),
              ),
            ),
        ],
      ),
    );
  }

  void showRowDetails(ReturnRow r) {
    final src = r.source;
    if (src == null) return;
    final perUnit = r.billedQty > 0 ? r.lineTotal / r.billedQty : r.price;
    LineDetailsSheet.showSaleLine(
      context,
      src,
      extra: [
        InfoItem('Sold', Money.qty(r.billedQty)),
        InfoItem('Returning', Money.qty(r.returnQty), color: AppColors.primary),
        InfoItem('Paid per unit', Money.format(perUnit)),
        InfoItem(
          'Est. refund',
          Money.format(perUnit * r.returnQty),
          color: AppColors.error,
        ),
      ],
    );
  }

  Widget reasonCard() {
    return BillSectionCard(
      title: 'Reason',
      icon: Icons.help_outline_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: quickReasons.map((r) {
              final sel = reasonController.text.trim() == r;
              return ChoiceChip(
                label: Text(r),
                selected: sel,
                showCheckmark: false,
                onSelected: submitting
                    ? null
                    : (_) => setState(() {
                        reasonController.text = r;
                        showReasonError = false;
                      }),
                selectedColor: AppColors.accentLight,
                backgroundColor: AppColors.cardBackground,
                side: BorderSide(
                  color: sel ? AppColors.primary : AppColors.border,
                ),
                labelStyle: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: sel ? AppColors.primary : AppColors.textPrimary,
                ),
                visualDensity: VisualDensity.compact,
              );
            }).toList(),
          ),
          AppSpacing.gapSm,
          TextField(
            controller: reasonController,
            enabled: !submitting,
            maxLength: 200,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() => showReasonError = false),
            cursorColor: AppColors.inputCursor,
            style: const TextStyle(fontSize: 14),
            decoration: _decoration(
              hint: 'Why is the customer returning? *',
              error: showReasonError ? 'Reason is required' : null,
            ),
          ),
          AppSpacing.gapXs,
          TextField(
            controller: remarksController,
            enabled: !submitting,
            maxLength: 250,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            cursorColor: AppColors.inputCursor,
            style: const TextStyle(fontSize: 14),
            decoration: _decoration(hint: 'Remarks (optional)'),
          ),
        ],
      ),
    );
  }

  static InputDecoration _decoration({required String hint, String? error}) =>
      InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.inputHint, fontSize: 14),
        errorText: error,
        counterText: '',
        filled: true,
        fillColor: AppColors.inputFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(
            color: AppColors.inputBorderFocused,
            width: 1.4,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.inputBorderError),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(
            color: AppColors.inputBorderError,
            width: 1.4,
          ),
        ),
      );
}

class _SelectBillPrompt extends StatelessWidget {
  final VoidCallback onTap;
  final String? error;
  final bool loading;

  const _SelectBillPrompt({
    required this.onTap,
    this.error,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.accentLight,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        onTap: loading ? null : onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.lg,
            horizontal: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: AppColors.secondary, width: 1.4),
          ),
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: loading
                    ? const Padding(
                        padding: EdgeInsets.all(15),
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: AppColors.iconOnPrimary,
                        ),
                      )
                    : const Icon(
                        Icons.search_rounded,
                        color: AppColors.iconOnPrimary,
                        size: 26,
                      ),
              ),
              AppSpacing.gapSm,
              const Text(
                'Select the bill',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.accentDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                error ?? 'Search by invoice number, customer or phone',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: error != null
                      ? AppColors.error
                      : AppColors.iconDefault,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReturnRowTile extends StatelessWidget {
  final ReturnRow row;
  final bool enabled;
  final ValueChanged<double> onQty;
  final ValueChanged<double> onFreeQty;
  final VoidCallback onDetails;

  const _ReturnRowTile({
    required this.row,
    required this.enabled,
    required this.onQty,
    required this.onFreeQty,
    required this.onDetails,
  });

  @override
  Widget build(BuildContext context) {
    final selected = row.isSelected;
    final perUnit = row.billedQty > 0
        ? (row.lineTotal / row.billedQty)
        : row.price;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: selected ? AppColors.cardBackground : AppColors.inputFill,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.55)
              : AppColors.border,
          width: selected ? 1.3 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: selected ? AppColors.primary : AppColors.iconDisabled,
              ),
              AppSpacing.gapXs,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.displayName,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? AppColors.textPrimary
                            : AppColors.iconDefault,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (row.batchNumber.isNotEmpty)
                          'Batch ${row.batchNumber}',
                        if (row.expiryDate != null)
                          'Exp ${BillDateFormat.expiry(row.expiryDate)}',
                        'Sold ${Money.qty(row.billedQty)}${row.uomName.isEmpty ? '' : ' ${row.uomName}'}',
                      ].join('  ·  '),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.inputHint,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: onDetails,
                borderRadius: BorderRadius.circular(20),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Details',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          AppSpacing.gapSm,
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${Money.format(perUnit)} / unit paid',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.iconDefault,
                      ),
                    ),
                    Text(
                      selected
                          ? Money.format(perUnit * row.returnQty)
                          : 'Not returned',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? AppColors.error
                            : AppColors.iconDisabled,
                      ),
                    ),
                  ],
                ),
              ),
              QtyStepper(
                value: row.returnQty,
                min: 0,
                max: row.billedQty,
                compact: true,
                enabled: enabled,
                onChanged: onQty,
              ),
            ],
          ),
          if (row.billedFreeQty > 0) ...[
            AppSpacing.gapXs,
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Free quantity',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.iconDefault,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                QtyStepper(
                  value: row.freeQty,
                  min: 0,
                  max: row.billedFreeQty,
                  compact: true,
                  enabled: enabled,
                  onChanged: onFreeQty,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
