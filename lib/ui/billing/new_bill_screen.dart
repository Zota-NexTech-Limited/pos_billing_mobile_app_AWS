import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/billing/billing_bloc/billing_bloc.dart';
import 'package:pos_billing/components/animation_components/animated_entry.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/billing/address_sheet.dart';
import 'package:pos_billing/components/billing/alternatives_sheet.dart';
import 'package:pos_billing/components/billing/bill_bottom_bar.dart';
import 'package:pos_billing/components/billing/bill_line_sheet.dart';
import 'package:pos_billing/components/billing/bill_quick_actions.dart';
import 'package:pos_billing/components/billing/bill_line_tiles.dart';
import 'package:pos_billing/components/billing/bill_section_card.dart';
import 'package:pos_billing/components/billing/billing_list_skeleton.dart';
import 'package:pos_billing/components/billing/customer_picker_sheet.dart';
import 'package:pos_billing/components/billing/doctor_picker_sheet.dart';
import 'package:pos_billing/components/billing/item_picker_sheet.dart';
import 'package:pos_billing/components/billing/past_bills_sheet.dart';
import 'package:pos_billing/components/billing/payment_sheet.dart';
import 'package:pos_billing/components/billing/product_details_sheet.dart';
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/components/common/confirm_dialog.dart';
import 'package:pos_billing/components/common/initials_avatar.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_session.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/bill_row.dart';
import 'package:pos_billing/models/billing/billing_lookup_models.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';
import 'package:pos_billing/models/party/party_list_model.dart';
import 'package:pos_billing/ui/billing/bill_detail_screen.dart';

/// New bill (or a resumed draft).
///
/// Same flow as the web billing screen:
///  1. opening a new bill creates a draft (POST /pos/sales/draft) – that mints the invoice no.
///  2. every change to the basket is saved to the draft (PATCH /pos/sales/:id); the server
///     prices each line from the price list and the screen takes those prices back.
///  3. Collect → payment sheet → POST /pos/sales/:id/save with the payments.
///
///   BlocProvider(create: (_) => BillingBloc(), child: const NewBillScreen())
///   BlocProvider(create: (_) => BillingBloc(), child: NewBillScreen(saleId: draftId))
class NewBillScreen extends StatefulWidget {
  final String? saleId;

  const NewBillScreen({super.key, this.saleId});

  @override
  State<NewBillScreen> createState() => _NewBillScreenState();
}

class _NewBillScreenState extends State<NewBillScreen> {
  late BillingBloc billingBloc;

  // draft
  String? saleId;
  String invoiceNumber = '';
  String defaultPriceListId = '';
  bool initialLoading = true;
  String? initialError;

  // customer / doctor
  String customerId = '';
  String customerName = '';
  String customerPhone = '';
  String customerPriceListId = '';
  DoctorModel? doctor;

  // basket
  final List<BillRow> rows = [];
  List<PosSaleLineModel> freeLines = [];

  // discount / remarks
  // Invoice Discount (bill level) and Header Discount (folded into every line as extra %)
  final TextEditingController discountController = TextEditingController();
  DiscountUnit discountUnit = DiscountUnit.amount;
  final TextEditingController headerDiscountController =
      TextEditingController();
  DiscountUnit headerUnit = DiscountUnit.percent;
  final TextEditingController remarksController = TextEditingController(
    text: 'Thanks for allowing us to serve you',
  );

  // saving
  int saveSeq = 0;
  int? inFlightRequestId;
  bool resaveQueued = false;
  int? explicitSaveRequestId;
  bool payAfterSave = false;
  final Set<int> pendingAddUids = {};
  Timer? saveDebounce;

  /// Qty / free qty of each row (by uid) as sent in the save that is in flight. When that save
  /// answers, a row the cashier changed since then keeps the cashier's value – the reply is
  /// already out of date for it, and the next save sends the new value.
  Map<int, ({double qty, double freeQty})> sentQty = {};

  // paying
  Completer<bool>? payCompleter;
  bool paying = false;
  bool paymentSheetOpen = false;
  String? paidSaleId;

  bool get isSaving =>
      inFlightRequestId != null || saveDebounce?.isActive == true;

  String get billPriceListId =>
      customerPriceListId.isNotEmpty ? customerPriceListId : defaultPriceListId;

  double get discountValue =>
      double.tryParse(discountController.text.trim()) ?? 0.0;

  double get headerValue =>
      double.tryParse(headerDiscountController.text.trim()) ?? 0.0;

  BillTotals get totals => BillTotals.compute(
    rows,
    headerValue: headerValue,
    headerUnit: headerUnit,
    invoiceValue: discountValue,
    invoiceUnit: discountUnit,
  );

  @override
  void initState() {
    super.initState();
    billingBloc = BlocProvider.of<BillingBloc>(context);
    load();
  }

  void load() {
    setState(() {
      initialLoading = true;
      initialError = null;
    });
    if (widget.saleId == null && saleId == null) {
      billingBloc.add(const CreateDraftBillEvent());
    } else {
      billingBloc.add(GetBillDetailEvent(saleId: saleId ?? widget.saleId!));
    }
  }

  @override
  void dispose() {
    saveDebounce?.cancel();
    discountController.dispose();
    headerDiscountController.dispose();
    remarksController.dispose();
    super.dispose();
  }

  ///****************************************************
  /// Draft saving

  Map<String, dynamic> buildBody({bool includeFreeLines = false}) {
    final discount = discountValue;
    final headerPct = totals.headerPct;
    return {
      'warehouse_id': AppSession.warehouseId,
      'customer_party_id': customerId.isEmpty ? null : customerId,
      'price_list_id': billPriceListId.isEmpty ? null : billPriceListId,
      if (customerPhone.isNotEmpty) 'customer_phone': customerPhone,
      if (doctor != null && doctor!.id.isNotEmpty) 'doctor_id': doctor!.id,
      if (doctor != null && doctor!.name.isNotEmpty)
        'doctor_name': doctor!.name,
      'is_store_pick_up': false,
      // sent in the unit it was typed in – never both keys
      if (discountUnit == DiscountUnit.percent)
        'invoice_discount_percentage': BillingCalc.round2(discount)
      else
        'invoice_discount_amount': BillingCalc.round2(discount),
      'remarks': remarksController.text.trim(),
      'lines': [
        ...rows
            .where((r) => r.qty > 0)
            .map((r) => r.toLineJson(headerPct: headerPct)),
        // /save re-applies schemes but doesn't add free goods – re-send them as the draft holds them
        if (includeFreeLines)
          ...freeLines.map(
            (l) => {
              'item_id': l.itemId,
              'batch_id': l.batchId,
              'location_id': l.locationId,
              'uom_group_line_id': l.uomGroupLineId,
              'quantity': 0,
              'free_quantity': l.freeQuantity,
              'discount_percentage': 0,
              'discount_amount': 0,
              'gst_percentage': l.gstPercentage,
            },
          ),
      ],
    };
  }

  /// Saves the basket now; if a save is already running, one more runs right after it.
  void saveDraft({bool explicit = false}) {
    saveDebounce?.cancel();
    final id = saleId;
    if (id == null) return;
    if (inFlightRequestId != null) {
      resaveQueued = true;
      if (explicit) explicitSaveRequestId = -1; // mark: report on the next save
      setState(() {});
      return;
    }
    final requestId = ++saveSeq;
    sentQty = {for (final r in rows) r.uid: (qty: r.qty, freeQty: r.freeQty)};
    setState(() {
      inFlightRequestId = requestId;
      resaveQueued = false;
      if (explicit || explicitSaveRequestId == -1)
        explicitSaveRequestId = requestId;
    });
    billingBloc.add(
      UpdateDraftBillEvent(saleId: id, body: buildBody(), requestId: requestId),
    );
  }

  /// For quantity taps – wait for the cashier to stop tapping.
  void scheduleSave() {
    saveDebounce?.cancel();
    saveDebounce = Timer(const Duration(milliseconds: 700), saveDraft);
    setState(() {});
  }

  ///****************************************************
  /// Bloc listener

  void onBillingStateChanged(BuildContext context, BillingState state) {
    if (state is CreateDraftBillSuccessState) {
      setState(() {
        saleId = state.saleId;
        invoiceNumber = state.invoiceNumber;
        defaultPriceListId = state.priceListId;
        initialLoading = false;
      });
    } else if (state is CreateDraftBillFailedState) {
      setState(() {
        initialLoading = false;
        initialError = state.message;
      });
    } else if (state is GetBillDetailSuccessState) {
      applyDraft(state.detail);
    } else if (state is GetBillDetailFailedState) {
      setState(() {
        initialLoading = false;
        initialError = state.message;
      });
    } else if (state is UpdateDraftBillSuccessState) {
      onDraftSaved(state);
    } else if (state is UpdateDraftBillFailedState) {
      onDraftSaveFailed(state);
    } else if (state is PayBillLoadingState) {
      setState(() => paying = true);
    } else if (state is PayBillSuccessState) {
      paidSaleId = state.saleId;
      if (state.invoiceNumber.isNotEmpty) invoiceNumber = state.invoiceNumber;
      payCompleter?.complete(true);
      payCompleter = null;
      // with the payment sheet open, leave once it has closed (see openPayment)
      if (!paymentSheetOpen) goToPaidBill();
    } else if (state is PayBillFailedState) {
      payCompleter?.complete(false);
      payCompleter = null;
      setState(() => paying = false);
      AppToast.error(
        context,
        noPriceMessage(state.message) ?? state.message,
        title: 'Payment not saved',
      );
    }
  }

  void applyDraft(SaleDetailModel d) {
    if (d.sale.orderStatus != BillOrderStatus.draft) {
      setState(() {
        initialLoading = false;
        initialError =
            'This bill is already ${d.sale.orderStatus.label.toLowerCase()} and can no longer be edited.';
      });
      return;
    }
    setState(() {
      saleId = d.sale.id;
      invoiceNumber = d.sale.invoiceNumber;
      defaultPriceListId = d.sale.priceListId;
      customerId = d.sale.customerPartyId;
      customerName = d.sale.customerName;
      customerPhone = d.sale.customerPhone;
      doctor = d.sale.doctorName.isEmpty
          ? null
          : DoctorModel(id: d.sale.doctorId, name: d.sale.doctorName);
      if (d.sale.remarks.isNotEmpty) remarksController.text = d.sale.remarks;
      if (d.sale.invoiceDiscountPercentage > 0) {
        discountUnit = DiscountUnit.percent;
        discountController.text = Money.qty(d.sale.invoiceDiscountPercentage);
      } else if (d.sale.invoiceDiscountAmount > 0) {
        discountUnit = DiscountUnit.amount;
        discountController.text = d.sale.invoiceDiscountAmount.toStringAsFixed(
          2,
        );
      }
      rows
        ..clear()
        ..addAll(d.paidLines.map(BillRow.fromSaleLine));
      freeLines = d.freeLines;
      initialLoading = false;
    });
  }

  void onDraftSaved(UpdateDraftBillSuccessState state) {
    if (state.requestId != inFlightRequestId) return;
    final paidLines = state.lines.where((l) => !l.isFreeGoods).toList();
    setState(() {
      for (final r in rows) {
        for (final l in paidLines) {
          if (r.matches(l)) {
            final sent = sentQty[r.uid];
            final editedSince =
                sent == null || sent.qty != r.qty || sent.freeQty != r.freeQty;
            r.syncFrom(l, keepQty: editedSince);
            break;
          }
        }
        // a line the server kept unchanged without echoing it back still counts as priced
        r.priced = true;
      }
      freeLines = state.lines.where((l) => l.isFreeGoods).toList();
      pendingAddUids.clear();
      inFlightRequestId = null;
    });

    if (resaveQueued) {
      // a change came in while saving – save again (and report the explicit save after that)
      if (explicitSaveRequestId == state.requestId) explicitSaveRequestId = -1;
      saveDraft();
      return;
    }
    if (explicitSaveRequestId == state.requestId) {
      explicitSaveRequestId = null;
      AppToast.success(
        context,
        'You can finish it later from the Drafts filter.',
        title: 'Draft saved',
      );
      Navigator.pop(context, true);
      return;
    }
    if (payAfterSave) {
      payAfterSave = false;
      openPayment();
    }
  }

  void onDraftSaveFailed(UpdateDraftBillFailedState state) {
    if (state.requestId != inFlightRequestId) return;
    final message = noPriceMessage(state.message) ?? state.message;
    final removed = rows.where((r) => pendingAddUids.contains(r.uid)).toList();
    setState(() {
      // an item that couldn't be saved is taken back off, so the bill shows only what's saved
      rows.removeWhere((r) => pendingAddUids.contains(r.uid));
      pendingAddUids.clear();
      inFlightRequestId = null;
      resaveQueued = false;
      payAfterSave = false;
      explicitSaveRequestId = null;
    });
    AppToast.error(
      context,
      message,
      title: removed.isNotEmpty
          ? "Couldn't add ${removed.first.displayName}"
          : "Couldn't save the bill",
    );
  }

  /// "No price for item <id> batch <id>" → item / batch name the cashier knows.
  String? noPriceMessage(String raw) {
    if (!raw.toLowerCase().contains('no price')) return null;
    final names = rows
        .where((r) => !r.priced)
        .map((r) => r.displayName)
        .toList();
    return 'No price-list price for ${names.isEmpty ? 'this item' : '“${names.first}”'} – add it to the price list before billing it.';
  }

  ///****************************************************
  /// Actions

  Future<void> addItems({bool scan = false}) async {
    final added = await ItemPickerSheet.show(
      context,
      itemIdsOnBill: rows.map((r) => r.itemId).toSet(),
      startWithScan: scan,
    );
    if (added == null || added.isEmpty || !mounted) return;
    setState(() {
      rows.addAll(added);
      pendingAddUids.addAll(added.map((r) => r.uid));
    });
    saveDraft();
  }

  /// Tap a line → full details; change qty / Disc % / batch, or jump to product / alternatives.
  Future<void> openLine(BillRow row) async {
    final result = await BillLineSheet.show(
      context,
      row: row,
      headerPct: totals.headerPct,
    );
    if (result == null || !mounted) return;
    switch (result.action) {
      case LineAction.update:
        final updated = result.row!;
        setState(() {
          final i = rows.indexWhere((r) => r.uid == updated.uid);
          if (i >= 0) rows[i] = updated;
        });
        saveDraft();
      case LineAction.remove:
        setState(() => rows.removeWhere((r) => r.uid == row.uid));
        saveDraft();
      case LineAction.productDetails:
        openProductDetails(itemId: row.itemId);
      case LineAction.alternatives:
        openAlternatives(from: row);
    }
  }

  List<AltTarget> get itemsOnBill {
    final seen = <String>{};
    return [
      for (final r in rows)
        if (seen.add(r.itemId))
          AltTarget(r.itemId, r.itemCode.isNotEmpty ? r.itemCode : r.itemName),
    ];
  }

  /// Alternatives (A) – pick a substitute, then add it like any item.
  Future<void> openAlternatives({BillRow? from}) async {
    final picked = await AlternativesSheet.show(
      context,
      target: from == null
          ? null
          : AltTarget(
              from.itemId,
              from.itemCode.isNotEmpty ? from.itemCode : from.itemName,
            ),
      itemsOnBill: itemsOnBill,
      itemIdsOnBill: rows.map((r) => r.itemId).toSet(),
    );
    if (picked == null || !mounted) return;
    final added = await ItemPickerSheet.show(
      context,
      itemIdsOnBill: rows.map((r) => r.itemId).toSet(),
      initialItem: picked,
    );
    if (added == null || added.isEmpty || !mounted) return;
    setState(() {
      rows.addAll(added);
      pendingAddUids.addAll(added.map((r) => r.uid));
    });
    saveDraft();
  }

  /// Product Details (D) – the given item, else the last item on the bill.
  Future<void> openProductDetails({String? itemId}) async {
    final id = itemId ?? (rows.isEmpty ? null : rows.last.itemId);
    if (id == null) {
      AppToast.info(
        context,
        'Add an item to the bill to see its details.',
        title: 'No item yet',
      );
      return;
    }
    await ProductDetailsSheet.show(
      context,
      itemId: id,
      itemsOnBill: itemsOnBill,
    );
  }

  /// Past Bills (P) – re-add lines from an earlier bill.
  Future<void> openPastBills() async {
    final result = await PastBillsSheet.show(
      context,
      customerId: customerId,
      customerName: customerName,
      customerPhone: customerPhone,
      itemIdsOnBill: rows.map((r) => r.itemId).toSet(),
    );
    if (result == null || !mounted) return;
    final existing = rows.map((r) => r.itemId).toSet();
    final added = result.rows
        .where((r) => !existing.contains(r.itemId))
        .toList();
    if (added.isNotEmpty) {
      setState(() {
        rows.addAll(added);
        pendingAddUids.addAll(added.map((r) => r.uid));
      });
      saveDraft();
      final n = added.map((r) => r.itemId).toSet().length;
      AppToast.success(
        context,
        'Added $n ${n == 1 ? 'item' : 'items'} from the past bill',
      );
    }
    if (result.short.isNotEmpty || result.skipped.isNotEmpty) {
      AppToast.warning(
        context,
        [
          if (result.short.isNotEmpty)
            'Not enough stock: ${result.short.join(', ')}',
          if (result.skipped.isNotEmpty)
            'Not added: ${result.skipped.join(', ')}',
        ].join('. '),
        title: added.isEmpty ? 'Nothing added' : 'Some items need attention',
      );
    }
  }

  /// Address Details (L) – the bill customer's addresses.
  Future<void> openAddresses() async {
    if (customerId.isEmpty) {
      AppToast.info(
        context,
        'Select a customer to see their addresses.',
        title: 'Walk-in customer',
      );
      return;
    }
    await AddressSheet.show(
      context,
      partyId: customerId,
      partyName: customerName.isEmpty ? customerPhone : customerName,
    );
  }

  Future<void> pickCustomer() async {
    final pick = await CustomerPickerSheet.show(
      context,
      selectedId: customerId,
    );
    if (pick == null || !mounted) return;
    final PartyListModel? p = pick.party;
    setState(() {
      customerId = p?.id ?? '';
      customerName = p?.displayName ?? '';
      customerPhone = p?.phonePrimary ?? '';
      customerPriceListId = p?.priceListId ?? '';
    });
    // the customer's own price list may change line prices – re-save to re-price
    saveDraft();
  }

  Future<void> pickDoctor() async {
    final pick = await DoctorPickerSheet.show(context, selectedId: doctor?.id);
    if (pick == null || !mounted) return;
    setState(() => doctor = pick.doctor);
    scheduleSave();
  }

  void changeQty(BillRow row, double qty) {
    setState(() => row.qty = qty);
    scheduleSave();
  }

  Future<void> removeRow(BillRow row) async {
    final ok = await ConfirmDialog.show(
      context,
      title: 'Remove item?',
      message: '${row.displayName} will be taken off this bill.',
      confirmLabel: 'Remove',
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !mounted) return;
    setState(() => rows.removeWhere((r) => r.uid == row.uid));
    saveDraft();
  }

  Future<void> editRowDiscount(BillRow row) async {
    final controller = TextEditingController(
      text: row.discountPercentage > 0 ? Money.qty(row.discountPercentage) : '',
    );
    final value = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        ),
        title: Text(
          'Discount · ${row.displayName}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d{0,2}(\.\d{0,2})?')),
          ],
          cursorColor: AppColors.inputCursor,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          decoration: const InputDecoration(
            suffixText: '%',
            hintText: '0',
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppColors.primary, width: 2),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 0.0),
            child: const Text(
              'Clear',
              style: TextStyle(color: AppColors.iconDefault),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(
              ctx,
              double.tryParse(controller.text.trim()) ?? 0.0,
            ),
            child: const Text(
              'Apply',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    // (controller not disposed here – the dialog may still be animating out)
    if (value == null || !mounted) return;
    setState(() => row.discountPercentage = value);
    saveDraft();
  }

  String? validateForPayment() {
    if (rows.isEmpty) return 'Add at least one item';
    if (rows.any((r) => r.locationId.isEmpty))
      return 'An item has no stock location – remove and re-add it';
    if (rows.any((r) => r.batchId.isEmpty))
      return 'An item has no batch – remove and re-add it';
    if (rows.any((r) => r.uomGroupLineId.isEmpty))
      return 'An item has no valid unit – remove and re-add it';
    final over = rows.where((r) => r.availQty != null && r.qty > r.availQty!);
    if (over.isNotEmpty)
      return 'Only ${Money.qty(over.first.availQty!)} of ${over.first.displayName} is in stock';
    final t = totals;
    if (t.headerDiscount > t.linesTotal)
      return 'Header discount is more than the items total';
    if (t.invoiceDiscount > t.afterHeader)
      return 'Invoice discount is more than the bill amount';
    return null;
  }

  /// Collect → make sure the latest basket is saved (and priced) first.
  void collect() {
    FocusManager.instance.primaryFocus?.unfocus();
    final error = validateForPayment();
    if (error != null) {
      AppToast.error(context, error, title: 'Check the bill');
      return;
    }
    if (isSaving || rows.any((r) => !r.priced)) {
      payAfterSave = true;
      saveDraft();
      return;
    }
    openPayment();
  }

  Future<void> openPayment() async {
    final total = totals.grandTotal;
    if (total <= 0) {
      final ok = await ConfirmDialog.show(
        context,
        title: 'Complete a ₹0 bill?',
        message:
            'Nothing is due on this bill. It will be completed without a payment.',
        confirmLabel: 'Complete',
        icon: Icons.receipt_long_rounded,
      );
      if (ok) submitPayment([]);
      return;
    }
    if (!mounted) return;
    paymentSheetOpen = true;
    final ok = await PaymentSheet.show(
      context,
      total: total,
      onSubmit: submitPayment,
    );
    paymentSheetOpen = false;
    if (ok == true && mounted && paidSaleId != null) goToPaidBill();
  }

  void goToPaidBill() {
    final id = paidSaleId;
    if (id == null || !mounted) return;
    HapticFeedback.mediumImpact();
    AppToast.success(
      context,
      '${Money.format(totals.grandTotal)} collected',
      title: 'Bill $invoiceNumber completed',
    );
    Navigator.pushReplacement(
      context,
      SlidePageRoute(
        page: BlocProvider(
          create: (context) => BillingBloc(),
          child: BillDetailScreen(saleId: id, justPaid: true),
        ),
      ),
    );
  }

  Future<bool> submitPayment(List<PaymentEntry> payments) {
    final id = saleId;
    if (id == null) return Future.value(false);
    final completer = Completer<bool>();
    payCompleter = completer;
    billingBloc.add(
      PayBillEvent(
        saleId: id,
        body: {
          ...buildBody(includeFreeLines: true),
          'payments': payments.map((p) => p.toJson()).toList(),
        },
      ),
    );
    return completer.future;
  }

  void close() {
    // flush a pending quantity change before leaving
    if (saveDebounce?.isActive == true) saveDraft();
    Navigator.pop(context, true);
  }

  ///****************************************************
  /// UI

  @override
  Widget build(BuildContext context) {
    final t = totals;
    final ready = !initialLoading && initialError == null;
    return BlocListener<BillingBloc, BillingState>(
      listener: onBillingStateChanged,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) close();
        },
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: Scaffold(
            backgroundColor: AppColors.background,
            body: Column(
              children: [
                AppHeaderBar(
                  title: invoiceNumber.isEmpty ? 'New bill' : invoiceNumber,
                  subtitle: !ready
                      ? 'Starting bill…'
                      : isSaving
                      ? 'Saving…'
                      : 'Draft · auto-saved · ${BillDateFormat.date(DateTime.now())}',
                  onBack: close,
                ),
                Expanded(child: body()),
              ],
            ),
            bottomNavigationBar: ready
                ? BillBottomBar(
                    caption: 'Grand total',
                    amount: t.grandTotal,
                    subtitle: rows.isEmpty
                        ? 'No items yet'
                        : '${rows.length} ${rows.length == 1 ? 'item' : 'items'} · ${Money.qty(t.itemCount)} qty',
                    secondaryLabel: 'Draft',
                    onSecondary: rows.isEmpty || paying
                        ? null
                        : () => saveDraft(explicit: true),
                    secondaryLoading: explicitSaveRequestId != null,
                    primaryLabel: 'Collect',
                    primaryIcon: Icons.payments_rounded,
                    primaryLoading: payAfterSave || paying,
                    onPrimary: rows.isEmpty ? null : collect,
                  )
                : null,
          ),
        ),
      ),
    );
  }

  Widget body() {
    if (initialLoading) return const BillingFormSkeleton();
    if (initialError != null) {
      return AppStateView(
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.error,
        title: "Couldn't open the bill",
        message: initialError,
        actionLabel: 'Try again',
        onAction: load,
      );
    }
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
          duration: const Duration(milliseconds: 400),
          direction: AnimationDirection.top,
          offset: 0.2,
          child: BillQuickActions(
            actions: [
              QuickAction(
                icon: Icons.swap_horiz_rounded,
                label: 'Alternatives',
                onTap: paying ? null : () => openAlternatives(),
              ),
              const QuickAction(
                icon: Icons.storefront_outlined,
                label: 'Other stores',
                disabled: true,
              ),
              QuickAction(
                icon: Icons.inventory_2_outlined,
                label: 'Product',
                onTap: () => openProductDetails(),
              ),
              QuickAction(
                icon: Icons.description_outlined,
                label: 'Past bills',
                onTap: paying ? null : openPastBills,
              ),
              QuickAction(
                icon: Icons.location_on_outlined,
                label: 'Address',
                onTap: openAddresses,
              ),
            ],
          ),
        ),
        AppSpacing.gapSm,
        AnimatedEntry(
          duration: const Duration(milliseconds: 450),
          child: customerCard(),
        ),
        AppSpacing.gapSm,
        AnimatedEntry(
          delay: const Duration(milliseconds: 80),
          duration: const Duration(milliseconds: 450),
          child: itemsCard(),
        ),
        AppSpacing.gapSm,
        AnimatedEntry(
          delay: const Duration(milliseconds: 160),
          duration: const Duration(milliseconds: 450),
          child: discountCard(t),
        ),
        AppSpacing.gapSm,
        AnimatedEntry(
          delay: const Duration(milliseconds: 240),
          duration: const Duration(milliseconds: 450),
          child: summaryCard(t),
        ),
      ],
    );
  }

  Widget customerCard() {
    return BillSectionCard(
      title: 'Customer',
      icon: Icons.person_rounded,
      child: Column(
        children: [
          _PickerRow(
            leading: customerId.isEmpty
                ? const _IconCircle(icon: Icons.storefront_rounded)
                : InitialsAvatar(initials: _initials(customerName), size: 40),
            title: customerId.isEmpty
                ? 'Walk-in customer'
                : (customerName.isEmpty ? customerPhone : customerName),
            subtitle: customerId.isEmpty
                ? 'Tap to select or add a customer'
                : (customerPhone.isEmpty ? 'No phone' : customerPhone),
            action: customerId.isEmpty ? 'Select' : 'Change',
            onTap: paying ? null : pickCustomer,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Divider(height: 1, color: AppColors.divider),
          ),
          _PickerRow(
            leading: const _IconCircle(icon: Icons.medical_services_outlined),
            title: doctor == null
                ? 'Prescribing doctor'
                : 'Dr. ${doctor!.name}',
            subtitle: doctor == null ? 'Optional' : 'Prescription',
            action: doctor == null ? 'Add' : 'Change',
            onTap: paying ? null : pickDoctor,
          ),
        ],
      ),
    );
  }

  Widget itemsCard() {
    return BillSectionCard(
      title: 'Items',
      subtitle: rows.isEmpty
          ? 'Search and add medicines'
          : '${rows.length} on this bill',
      icon: Icons.shopping_basket_rounded,
      trailing: rows.isEmpty
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CardActionButton(
                  label: 'Scan',
                  icon: Icons.qr_code_scanner_rounded,
                  onTap: paying ? null : () => addItems(scan: true),
                ),
                AppSpacing.gapXxs,
                CardActionButton(
                  label: 'Add item',
                  icon: Icons.add_rounded,
                  onTap: paying ? null : addItems,
                ),
              ],
            ),
      child: rows.isEmpty
          ? Center(
              child: _AddFirstItem(
                onTap: addItems,
                onScan: () => addItems(scan: true),
              ),
            )
          : Column(
              children: [
                for (int i = 0; i < rows.length; i++) ...[
                  if (i > 0) AppSpacing.gapXs,
                  BillRowTile(
                    key: ValueKey(rows[i].uid),
                    row: rows[i],
                    index: i,
                    enabled: !paying,
                    onQtyChanged: (q) => changeQty(rows[i], q),
                    onRemove: () => removeRow(rows[i]),
                    onEditDiscount: () => editRowDiscount(rows[i]),
                    onTap: () => openLine(rows[i]),
                  ),
                ],
                for (final f in freeLines) ...[
                  AppSpacing.gapXs,
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(
                        color: AppColors.success.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.card_giftcard_rounded,
                          size: 18,
                          color: AppColors.success,
                        ),
                        AppSpacing.gapXs,
                        Expanded(
                          child: Text(
                            '${f.displayName} · free × ${Money.qty(f.freeQuantity)}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.success,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget discountCard(BillTotals t) {
    return BillSectionCard(
      title: 'Discount & note',
      icon: Icons.local_offer_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _discountRow(
            label: 'Header discount',
            hint: 'Added to every item\'s discount',
            controller: headerDiscountController,
            unit: headerUnit,
            onUnit: (u) {
              setState(() => headerUnit = u);
              scheduleSave();
            },
          ),
          if (t.headerDiscount > t.linesTotal && rows.isNotEmpty)
            _errorText('Header discount is more than the items total'),
          AppSpacing.gapMd,
          _discountRow(
            label: 'Invoice discount',
            hint: 'Taken off the bill total',
            controller: discountController,
            unit: discountUnit,
            onUnit: (u) {
              setState(() => discountUnit = u);
              scheduleSave();
            },
          ),
          if (t.invoiceDiscount > t.afterHeader && rows.isNotEmpty)
            _errorText('Discount is more than the bill amount'),
          AppSpacing.gapMd,
          const Text(
            'Remarks',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.inputLabel,
            ),
          ),
          AppSpacing.gapXs,
          TextField(
            controller: remarksController,
            enabled: !paying,
            maxLines: 2,
            minLines: 1,
            maxLength: 250,
            textCapitalization: TextCapitalization.sentences,
            cursorColor: AppColors.inputCursor,
            style: const TextStyle(fontSize: 14),
            decoration: _fieldDecoration(hint: 'Printed on the bill'),
          ),
        ],
      ),
    );
  }

  Widget _errorText(String text) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        color: AppColors.error,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _discountRow({
    required String label,
    required String hint,
    required TextEditingController controller,
    required DiscountUnit unit,
    required ValueChanged<DiscountUnit> onUnit,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: label,
            children: [
              TextSpan(
                text: '  ·  $hint',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.inputHint,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.inputLabel,
          ),
        ),
        AppSpacing.gapXs,
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                enabled: !paying,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                onChanged: (_) => scheduleSave(),
                cursorColor: AppColors.inputCursor,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
                decoration: _fieldDecoration(
                  hint: '0',
                  prefix: unit == DiscountUnit.amount ? '₹ ' : null,
                  suffix: unit == DiscountUnit.percent ? '%' : null,
                ),
              ),
            ),
            AppSpacing.gapXs,
            SegmentedButton<DiscountUnit>(
              segments: const [
                ButtonSegment(value: DiscountUnit.percent, label: Text('%')),
                ButtonSegment(value: DiscountUnit.amount, label: Text('₹')),
              ],
              selected: {unit},
              showSelectedIcon: false,
              onSelectionChanged: paying ? null : (sel) => onUnit(sel.first),
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                backgroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? AppColors.primary
                      : AppColors.cardBackground,
                ),
                foregroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? AppColors.textOnPrimary
                      : AppColors.textPrimary,
                ),
                side: const WidgetStatePropertyAll(
                  BorderSide(color: AppColors.border),
                ),
                textStyle: const WidgetStatePropertyAll(
                  TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget summaryCard(BillTotals t) {
    return BillSectionCard(
      title: 'Bill summary',
      icon: Icons.summarize_rounded,
      trailing: rows.any((r) => !r.priced)
          ? const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: AppColors.primary,
                  ),
                ),
                SizedBox(width: 6),
                Text(
                  'Updating prices',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.iconDefault,
                  ),
                ),
              ],
            )
          : null,
      child: Column(
        children: [
          SummaryRow(label: 'Items total', value: Money.format(t.gross)),
          if (t.lineDiscount > 0)
            SummaryRow(
              label: 'Item discounts',
              value: '− ${Money.format(t.lineDiscount)}',
              valueColor: AppColors.success,
            ),
          if (t.headerDiscount > 0)
            SummaryRow(
              label: 'Header discount',
              hint: '${Money.qty(t.headerPct)}%',
              value: '− ${Money.format(t.headerDiscount)}',
              valueColor: AppColors.success,
            ),
          if (t.invoiceDiscount > 0)
            SummaryRow(
              label: 'Invoice discount',
              hint: discountUnit == DiscountUnit.percent
                  ? '${Money.qty(discountValue)}%'
                  : null,
              value: '− ${Money.format(t.invoiceDiscount)}',
              valueColor: AppColors.success,
            ),
          SummaryRow(label: 'Taxable value', value: Money.tax(t.taxable)),
          SummaryRow(label: 'CGST', value: Money.tax(t.cgst)),
          SummaryRow(label: 'SGST', value: Money.tax(t.sgst)),
          if (t.roundOff != 0)
            SummaryRow(
              label: 'Round off',
              value:
                  '${t.roundOff > 0 ? '+' : '−'} ${Money.format(t.roundOff.abs())}',
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xxs),
            child: Divider(height: 1, color: AppColors.divider),
          ),
          SummaryRow(
            label: 'Grand total',
            value: Money.format(t.grandTotal),
            emphasis: true,
            valueColor: AppColors.primary,
          ),
          const SizedBox(height: 2),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Prices include GST',
              style: TextStyle(fontSize: 11, color: AppColors.inputHint),
            ),
          ),
        ],
      ),
    );
  }

  static InputDecoration _fieldDecoration({
    String? hint,
    String? prefix,
    String? suffix,
  }) => InputDecoration(
    isDense: true,
    hintText: hint,
    hintStyle: const TextStyle(color: AppColors.inputHint, fontSize: 14),
    prefixText: prefix,
    suffixText: suffix,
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
  );

  static String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }
}

class _IconCircle extends StatelessWidget {
  final IconData icon;
  const _IconCircle({required this.icon});

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: AppColors.inputFill,
      shape: BoxShape.circle,
      border: Border.all(color: AppColors.border),
    ),
    child: Icon(icon, size: 20, color: AppColors.iconDefault),
  );
}

class _PickerRow extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final String action;
  final VoidCallback? onTap;

  const _PickerRow({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.action,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
        child: Row(
          children: [
            leading,
            AppSpacing.gapSm,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
                      fontSize: 12,
                      color: AppColors.iconDefault,
                    ),
                  ),
                ],
              ),
            ),
            CardActionButton(label: action, onTap: onTap),
          ],
        ),
      ),
    );
  }
}

/// Big dashed "add the first item" target in an empty bill.
class _AddFirstItem extends StatelessWidget {
  final VoidCallback onTap;
  final VoidCallback onScan;
  const _AddFirstItem({required this.onTap, required this.onScan});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.accentLight,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: CustomPaint(
          painter: _DashedBorderPainter(
            color: AppColors.primary.withValues(alpha: 0.5),
            radius: AppSpacing.radiusLg,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.lg,
              horizontal: AppSpacing.md,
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
                  child: const Icon(
                    Icons.add_rounded,
                    color: AppColors.iconOnPrimary,
                    size: 28,
                  ),
                ),
                AppSpacing.gapSm,
                const Text(
                  'Add the first item',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.accentDark,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Search by medicine name, generic or code',
                  style: TextStyle(fontSize: 12, color: AppColors.iconDefault),
                ),
                AppSpacing.gapSm,
                OutlinedButton.icon(
                  onPressed: onScan,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.primary),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 10,
                    ),
                  ),
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: const Text(
                    'Scan barcode',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double radius;

  _DashedBorderPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    for (final metric in path.computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
        d += 11;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter old) =>
      old.color != color || old.radius != radius;
}
