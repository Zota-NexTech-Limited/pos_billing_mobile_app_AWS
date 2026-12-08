import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/billing/billing_bloc/billing_bloc.dart';
import 'package:pos_billing/bloc/return_bill/return_bill_bloc/return_bill_bloc.dart';
import 'package:pos_billing/components/animation_components/animated_entry.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/app_bars/header_action_button.dart';
import 'package:pos_billing/components/billing/bill_bottom_bar.dart';
import 'package:pos_billing/components/billing/bill_line_tiles.dart';
import 'package:pos_billing/components/billing/bill_section_card.dart';
import 'package:pos_billing/components/billing/billing_list_skeleton.dart';
import 'package:pos_billing/components/billing/info_grid.dart';
import 'package:pos_billing/components/billing/status_pill.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/components/common/success_banner.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/config.dart';
import 'package:pos_billing/helper/invoice/paytm_receipt.dart';
import 'package:pos_billing/helper/paytm_edc.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';
import 'package:pos_billing/repository/invoice_print_repository.dart';
import 'package:pos_billing/ui/billing/invoice_print_preview_screen.dart';
import 'package:pos_billing/ui/billing/new_bill_screen.dart';
import 'package:pos_billing/ui/return_bill/new_return_screen.dart';

/// Read-only view of a completed / cancelled bill (GET /pos/sales/:id).
///
///   BlocProvider(create: (_) => BillingBloc(), child: BillDetailScreen(saleId: id))
class BillDetailScreen extends StatefulWidget {
  final String saleId;
  final bool justPaid;

  const BillDetailScreen({
    super.key,
    required this.saleId,
    this.justPaid = false,
  });

  @override
  State<BillDetailScreen> createState() => _BillDetailScreenState();
}

class _BillDetailScreenState extends State<BillDetailScreen> {
  late BillingBloc billingBloc;
  SaleDetailModel? detail;
  bool isLoading = true;
  String? errorMessage;
  late bool showPaidBanner = widget.justPaid;
  bool changed = false;
  bool preparingPrint = false;
  bool receiptPrinted = false; // Paytm machine: printed once, right after payment

  @override
  void initState() {
    super.initState();
    billingBloc = BlocProvider.of<BillingBloc>(context);
    load();
  }

  void load() => billingBloc.add(GetBillDetailEvent(saleId: widget.saleId));

  void onStateChanged(BuildContext context, BillingState state) {
    if (state is GetBillDetailLoadingState) {
      setState(() {
        isLoading = detail == null;
        errorMessage = null;
      });
    } else if (state is GetBillDetailSuccessState) {
      setState(() {
        detail = state.detail;
        isLoading = false;
      });
      // Paytm machine: the receipt prints on its own printer once the bill is paid.
      // (The Print button keeps opening the normal invoice preview.)
      if (Config.isForPaytmDevice && widget.justPaid && !receiptPrinted) {
        receiptPrinted = true;
        printOnPaytmMachine(state.detail);
      }
    } else if (state is GetBillDetailFailedState) {
      setState(() {
        isLoading = false;
        errorMessage = state.message;
      });
    }
  }

  Future<void> createReturn() async {
    final created = await Navigator.push<bool>(
      context,
      SlidePageRoute(
        page: BlocProvider(
          create: (context) => ReturnBillBloc(),
          child: NewReturnScreen(initialSaleId: widget.saleId),
        ),
      ),
    );
    if (created == true && mounted) {
      changed = true;
      load();
    }
  }

  Future<void> continueDraft() async {
    await Navigator.pushReplacement(
      context,
      SlidePageRoute(
        page: BlocProvider(
          create: (context) => BillingBloc(),
          child: NewBillScreen(saleId: widget.saleId),
        ),
      ),
    );
  }

  /// Prints the short receipt on the Paytm machine's built-in printer.
  Future<void> printOnPaytmMachine(SaleDetailModel d) async {
    final shop = await InvoicePrintRepository.instance.shop();
    final error = await PaytmEdc.printLines(PaytmReceipt.forSale(d, shop));
    if (error != null && mounted) {
      AppToast.error(context, error, title: "Couldn't print the receipt");
    }
  }

  /// Fill the tax invoice template with this bill and open the print preview.
  Future<void> printInvoice() async {
    final d = detail;
    if (d == null || preparingPrint) return;
    setState(() => preparingPrint = true);
    try {
      final html = await InvoicePrintRepository.instance.buildHtml(d);
      if (!mounted) return;
      await Navigator.push(
        context,
        SlidePageRoute(
          page: InvoicePrintPreviewScreen(
            html: html,
            documentName: d.sale.invoiceNumber.isNotEmpty
                ? d.sale.invoiceNumber
                : 'Invoice',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        AppToast.error(
          context,
          'Please try again.',
          title: "Couldn't prepare the invoice",
        );
      }
    } finally {
      if (mounted) setState(() => preparingPrint = false);
    }
  }

  void close() => Navigator.pop(context, changed || widget.justPaid);

  @override
  Widget build(BuildContext context) {
    final d = detail;
    return BlocListener<BillingBloc, BillingState>(
      listener: onStateChanged,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) close();
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              AppHeaderBar(
                title: d?.sale.invoiceNumber.isNotEmpty == true
                    ? d!.sale.invoiceNumber
                    : 'Bill',
                subtitle: d == null
                    ? 'Loading…'
                    : BillDateFormat.dateTime(d.sale.created),
                onBack: close,
                actions: [
                  if (d != null && d.sale.orderStatus != BillOrderStatus.draft)
                    preparingPrint
                        ? const Padding(
                            padding: EdgeInsets.all(10),
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.iconOnPrimary,
                              ),
                            ),
                          )
                        : HeaderActionButton(
                            icon: Icons.print_outlined,
                            tooltip: 'Print invoice',
                            onTap: printInvoice,
                          ),
                ],
              ),
              Expanded(child: body()),
            ],
          ),
          bottomNavigationBar: d == null ? null : bottomBar(d),
        ),
      ),
    );
  }

  Widget? bottomBar(SaleDetailModel d) {
    if (d.sale.orderStatus == BillOrderStatus.draft) {
      return BillBottomBar(
        caption: 'Draft total',
        amount: d.sale.totalAmount,
        primaryLabel: 'Continue',
        primaryIcon: Icons.edit_rounded,
        onPrimary: continueDraft,
      );
    }
    if (!d.sale.canBeReturned) return null;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: () =>
                      Navigator.popUntil(context, (r) => r.isFirst),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                  ),
                  icon: const Icon(Icons.home_rounded, size: 18),
                  label: const Text(
                    'Done',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
            AppSpacing.gapSm,
            Expanded(
              flex: 2,
              child: AppPrimaryButton(
                label: 'Create return',
                icon: Icons.assignment_return_rounded,
                onPressed: createReturn,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget body() {
    if (isLoading) return const BillingFormSkeleton();
    final d = detail;
    if (d == null) {
      return AppStateView(
        icon: Icons.cloud_off_rounded,
        iconColor: AppColors.error,
        title: "Couldn't load the bill",
        message: errorMessage,
        actionLabel: 'Try again',
        onAction: load,
      );
    }
    final s = d.sale;
    final roundOff = d.roundOff;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      children: [
        if (showPaidBanner) ...[
          AnimatedEntry(
            direction: AnimationDirection.top,
            child: SuccessBanner(
              title: 'Payment received',
              message: 'Bill ${s.invoiceNumber} is complete.',
              onClose: () => setState(() => showPaidBanner = false),
            ),
          ),
          AppSpacing.gapSm,
        ],
        AnimatedEntry(
          duration: const Duration(milliseconds: 450),
          child: HeroAmountCard(
            title: s.displayCustomer,
            subtitle: s.customerPhone.isNotEmpty && s.customerName.isNotEmpty
                ? s.customerPhone
                : 'Invoice ${s.invoiceNumber}',
            caption: 'Bill amount',
            amount: s.totalAmount,
            icon: Icons.receipt_long_rounded,
            badges: [
              StatusPill.order(s.orderStatus, onDark: true),
              if (s.orderStatus == BillOrderStatus.completed)
                StatusPill.payment(s.paymentStatus, onDark: true),
              if (s.isReturned) StatusPill.returned(onDark: true),
            ],
          ),
        ),
        AppSpacing.gapSm,
        AnimatedEntry(
          delay: const Duration(milliseconds: 80),
          duration: const Duration(milliseconds: 450),
          child: BillSectionCard(
            title: 'Details',
            icon: Icons.info_outline_rounded,
            child: Column(
              children: [
                InfoRow(
                  icon: Icons.tag_rounded,
                  label: 'Invoice no',
                  value: s.invoiceNumber.isEmpty ? '—' : s.invoiceNumber,
                ),
                InfoRow(
                  icon: Icons.event_rounded,
                  label: 'Billed on',
                  value: BillDateFormat.dateTime(s.created),
                ),
                InfoRow(
                  icon: Icons.person_outline_rounded,
                  label: 'Customer',
                  value: s.displayCustomer,
                ),
                if (s.doctorName.isNotEmpty)
                  InfoRow(
                    icon: Icons.medical_services_outlined,
                    label: 'Doctor',
                    value: 'Dr. ${s.doctorName}',
                  ),
                if (d.paymentSummary.isNotEmpty)
                  InfoRow(
                    icon: Icons.account_balance_wallet_outlined,
                    label: 'Paid by',
                    value: d.paymentSummary,
                  ),
              ],
            ),
          ),
        ),
        AppSpacing.gapSm,
        AnimatedEntry(
          delay: const Duration(milliseconds: 160),
          duration: const Duration(milliseconds: 450),
          child: BillSectionCard(
            title: 'Items',
            subtitle:
                '${d.paidLines.length} ${d.paidLines.length == 1 ? 'item' : 'items'}',
            icon: Icons.shopping_basket_rounded,
            child: Column(
              children: [
                for (int i = 0; i < d.lines.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: AppColors.divider),
                  InkWell(
                    onTap: () =>
                        LineDetailsSheet.showSaleLine(context, d.lines[i]),
                    child: SaleLineTile(line: d.lines[i], index: i),
                  ),
                ],
                if (d.lines.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      'No items on this bill',
                      style: TextStyle(color: AppColors.iconDefault),
                    ),
                  ),
              ],
            ),
          ),
        ),
        AppSpacing.gapSm,
        AnimatedEntry(
          delay: const Duration(milliseconds: 240),
          duration: const Duration(milliseconds: 450),
          child: BillSectionCard(
            title: 'Bill summary',
            icon: Icons.summarize_rounded,
            child: Column(
              children: [
                SummaryRow(
                  label: 'Items total',
                  value: Money.format(d.grossTotal),
                ),
                if (d.lineDiscountTotal > 0)
                  SummaryRow(
                    label: 'Item discounts',
                    value: '− ${Money.format(d.lineDiscountTotal)}',
                    valueColor: AppColors.success,
                  ),
                if (s.schemeDiscountAmount > 0)
                  SummaryRow(
                    label: 'Scheme discount',
                    value: '− ${Money.format(s.schemeDiscountAmount)}',
                    valueColor: AppColors.success,
                  ),
                if (d.invoiceDiscount > 0)
                  SummaryRow(
                    label: 'Invoice discount',
                    value: '− ${Money.format(d.invoiceDiscount)}',
                    valueColor: AppColors.success,
                  ),
                SummaryRow(
                  label: 'Taxable value',
                  value: Money.tax(d.taxableTotal),
                ),
                SummaryRow(label: 'CGST', value: Money.tax(d.cgstTotal)),
                SummaryRow(label: 'SGST', value: Money.tax(d.sgstTotal)),
                if (roundOff != 0 && roundOff.abs() < 1)
                  SummaryRow(
                    label: 'Round off',
                    value:
                        '${roundOff > 0 ? '+' : '−'} ${Money.format(roundOff.abs())}',
                  ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xxs),
                  child: Divider(height: 1, color: AppColors.divider),
                ),
                SummaryRow(
                  label: 'Grand total',
                  value: Money.format(s.totalAmount),
                  emphasis: true,
                  valueColor: AppColors.primary,
                ),
              ],
            ),
          ),
        ),
        if (d.payments.isNotEmpty) ...[
          AppSpacing.gapSm,
          AnimatedEntry(
            delay: const Duration(milliseconds: 320),
            duration: const Duration(milliseconds: 450),
            child: BillSectionCard(
              title: 'Payments',
              icon: Icons.payments_rounded,
              child: Column(
                children: [
                  for (final p in d.payments)
                    SummaryRow(label: p.label, value: Money.format(p.amount)),
                ],
              ),
            ),
          ),
        ],
        if (s.remarks.isNotEmpty) ...[
          AppSpacing.gapSm,
          BillSectionCard(
            title: 'Remarks',
            icon: Icons.notes_rounded,
            child: Text(
              s.remarks,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textPrimary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
