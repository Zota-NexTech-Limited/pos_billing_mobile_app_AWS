import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/components/common/confirm_dialog.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/return_bill/credit_note_model.dart';
import 'package:pos_billing/repository/invoice_print_repository.dart';
import 'package:pos_billing/ui/billing/invoice_print_preview_screen.dart';

/// One return bill (GET /pos/credit-notes/:id) with Void.
///
///   BlocProvider(create: (_) => ReturnBillBloc(), child: ReturnDetailScreen(id: id))
class ReturnDetailScreen extends StatefulWidget {
  final String id;

  const ReturnDetailScreen({super.key, required this.id});

  @override
  State<ReturnDetailScreen> createState() => _ReturnDetailScreenState();
}

class _ReturnDetailScreenState extends State<ReturnDetailScreen> {
  late ReturnBillBloc returnBillBloc;
  CreditNoteDetailModel? detail;
  bool isLoading = true;
  String? errorMessage;
  bool voiding = false;
  bool changed = false;
  bool preparingPrint = false;

  @override
  void initState() {
    super.initState();
    returnBillBloc = BlocProvider.of<ReturnBillBloc>(context);
    load();
  }

  void load() => returnBillBloc.add(GetReturnBillDetailEvent(id: widget.id));

  void onStateChanged(BuildContext context, ReturnBillState state) {
    if (state is GetReturnBillDetailLoadingState) {
      setState(() {
        isLoading = detail == null;
        errorMessage = null;
      });
    } else if (state is GetReturnBillDetailSuccessState) {
      setState(() {
        detail = state.detail;
        isLoading = false;
      });
    } else if (state is GetReturnBillDetailFailedState) {
      setState(() {
        isLoading = false;
        errorMessage = state.message;
      });
    } else if (state is VoidReturnBillLoadingState) {
      setState(() => voiding = true);
    } else if (state is VoidReturnBillSuccessState) {
      setState(() {
        voiding = false;
        changed = true;
      });
      AppToast.success(
        context,
        'The stock and refund have been reversed. The bill can be returned again.',
        title: 'Return cancelled',
      );
      load();
    } else if (state is VoidReturnBillFailedState) {
      setState(() => voiding = false);
      AppToast.error(context, state.message, title: "Couldn't void");
    }
  }

  Future<void> voidReturn(CreditNoteModel note) async {
    final ok = await ConfirmDialog.show(
      context,
      title: 'Void ${note.pcnNumber}?',
      message:
          'This reverses the return and its ${Money.format(note.totalAmount)} refund. This can\'t be undone.',
      confirmLabel: 'Void return',
      isDestructive: true,
      icon: Icons.block_rounded,
    );
    if (ok && mounted) returnBillBloc.add(VoidReturnBillEvent(id: note.id));
  }

  /// Fill the invoice template as a credit note and open the print preview.
  Future<void> printReturn() async {
    final d = detail;
    if (d == null || preparingPrint) return;
    setState(() => preparingPrint = true);
    try {
      final html = await InvoicePrintRepository.instance.buildReturnHtml(d);
      if (!mounted) return;
      await Navigator.push(
        context,
        SlidePageRoute(
          page: InvoicePrintPreviewScreen(
            html: html,
            documentName: d.note.pcnNumber.isNotEmpty
                ? d.note.pcnNumber
                : 'Credit Note',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        AppToast.error(
          context,
          'Please try again.',
          title: "Couldn't prepare the credit note",
        );
      }
    } finally {
      if (mounted) setState(() => preparingPrint = false);
    }
  }

  void close() => Navigator.pop(context, changed);

  @override
  Widget build(BuildContext context) {
    final d = detail;
    return BlocListener<ReturnBillBloc, ReturnBillState>(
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
                title: d?.note.pcnNumber.isNotEmpty == true
                    ? d!.note.pcnNumber
                    : 'Return bill',
                subtitle: d == null
                    ? 'Loading…'
                    : BillDateFormat.dateTime(d.note.created),
                onBack: close,
                actions: [
                  if (d != null && !d.note.isVoided)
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
                            tooltip: 'Print credit note',
                            onTap: printReturn,
                          ),
                ],
              ),
              Expanded(child: body()),
            ],
          ),
          bottomNavigationBar: d == null || d.note.isVoided
              ? null
              : BillBottomBar(
                  caption: 'Refunded',
                  amount: d.note.totalAmount,
                  amountColor: AppColors.error,
                  primaryLabel: 'Void return',
                  primaryIcon: Icons.block_rounded,
                  primaryLoading: voiding,
                  onPrimary: () => voidReturn(d.note),
                ),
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
        title: "Couldn't load the return",
        message: errorMessage,
        actionLabel: 'Try again',
        onAction: load,
      );
    }
    final n = d.note;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      children: [
        AnimatedEntry(
          duration: const Duration(milliseconds: 450),
          child: HeroAmountCard(
            title: n.displayCustomer,
            subtitle:
                'Against bill ${n.billInvoice.isEmpty ? '—' : n.billInvoice}',
            caption: n.isVoided ? 'Refund (cancelled)' : 'Refund amount',
            amount: n.totalAmount,
            icon: Icons.assignment_return_rounded,
            badges: [StatusPill.returnStatus(n.status, onDark: true)],
          ),
        ),
        if (n.isVoided) ...[
          AppSpacing.gapSm,
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.block_rounded, size: 18, color: AppColors.error),
                SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'This return was cancelled – stock and refund were reversed.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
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
                  label: 'Return no',
                  value: n.pcnNumber.isEmpty ? '—' : n.pcnNumber,
                ),
                InfoRow(
                  icon: Icons.receipt_long_outlined,
                  label: 'Original bill',
                  value: n.billInvoice.isEmpty ? '—' : n.billInvoice,
                ),
                InfoRow(
                  icon: Icons.event_rounded,
                  label: 'Returned on',
                  value: BillDateFormat.dateTime(n.created),
                ),
                InfoRow(
                  icon: Icons.help_outline_rounded,
                  label: 'Reason',
                  value: n.reason.isEmpty ? '—' : n.reason,
                ),
                if (n.remarks.isNotEmpty)
                  InfoRow(
                    icon: Icons.notes_rounded,
                    label: 'Remarks',
                    value: n.remarks,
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
            title: 'Returned items',
            subtitle:
                '${d.lines.length} ${d.lines.length == 1 ? 'item' : 'items'}',
            icon: Icons.inventory_2_rounded,
            child: Column(
              children: [
                for (int i = 0; i < d.lines.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: AppColors.divider),
                  InkWell(
                    onTap: () =>
                        LineDetailsSheet.showSaleLine(context, d.lines[i]),
                    child: SaleLineTile(
                      line: d.lines[i],
                      index: i,
                      isReturn: true,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        AppSpacing.gapSm,
        AnimatedEntry(
          delay: const Duration(milliseconds: 240),
          duration: const Duration(milliseconds: 450),
          child: BillSectionCard(
            title: 'Refund',
            icon: Icons.currency_rupee_rounded,
            child: Column(
              children: [
                if (d.refunds.isEmpty)
                  const SummaryRow(label: 'No refund recorded', value: '—')
                else
                  for (final r in d.refunds)
                    SummaryRow(label: r.label, value: Money.format(r.amount)),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xxs),
                  child: Divider(height: 1, color: AppColors.divider),
                ),
                SummaryRow(
                  label: 'Total refund',
                  value: Money.format(n.totalAmount),
                  emphasis: true,
                  valueColor: AppColors.error,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
