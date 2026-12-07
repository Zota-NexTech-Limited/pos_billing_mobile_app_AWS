import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/grn/grn_bloc/grn_bloc.dart';
import 'package:pos_billing/bloc/purchase_order/purchase_order_bloc/purchase_order_bloc.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/billing/bill_section_card.dart';
import 'package:pos_billing/components/billing/status_pill.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/components/common/confirm_dialog.dart';
import 'package:pos_billing/components/purchase_order/po_card.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/date_helper.dart';
import 'package:pos_billing/models/grn/grn_models.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';
import 'package:pos_billing/ui/grn/grn_create_screen.dart';

/// One purchase order: header, lines and – while it allows them – Place (send) / Cancel.
class PoDetailScreen extends StatefulWidget {
  final String id;
  const PoDetailScreen({super.key, required this.id});

  @override
  State<PoDetailScreen> createState() => _PoDetailScreenState();
}

class _PoDetailScreenState extends State<PoDetailScreen> {
  late PurchaseOrderBloc bloc;
  PurchaseOrderDetailModel? detail;
  bool loading = true;
  String? error;
  bool sending = false;
  bool cancelling = false;
  bool changed = false;

  @override
  void initState() {
    super.initState();
    bloc = BlocProvider.of<PurchaseOrderBloc>(context);
    load();
  }

  void load() => bloc.add(GetPurchaseOrderDetailEvent(id: widget.id));

  void onStateChanged(BuildContext context, PurchaseOrderState state) {
    if (state is GetPurchaseOrderDetailLoadingState) {
      setState(() {
        loading = detail == null;
        error = null;
      });
    } else if (state is GetPurchaseOrderDetailSuccessState) {
      setState(() {
        detail = state.detail;
        loading = false;
      });
    } else if (state is GetPurchaseOrderDetailFailedState) {
      setState(() {
        loading = false;
        error = state.message;
      });
    } else if (state is SendPurchaseOrderLoadingState) {
      setState(() => sending = true);
    } else if (state is SendPurchaseOrderSuccessState) {
      setState(() {
        sending = false;
        changed = true;
      });
      AppToast.success(
        context,
        state.salesOrderNumber.isEmpty
            ? 'Purchase order placed'
            : 'Purchase order placed · Sales order ${state.salesOrderNumber} created',
      );
      load();
    } else if (state is SendPurchaseOrderFailedState) {
      setState(() => sending = false);
      AppToast.error(context, state.message);
    } else if (state is CancelPurchaseOrderLoadingState) {
      setState(() => cancelling = true);
    } else if (state is CancelPurchaseOrderSuccessState) {
      setState(() {
        cancelling = false;
        changed = true;
      });
      AppToast.success(context, 'Purchase order cancelled');
      load();
    } else if (state is CancelPurchaseOrderFailedState) {
      setState(() => cancelling = false);
      AppToast.error(context, state.message);
    }
  }

  Future<void> send(PurchaseOrderModel o) async {
    final ok = await ConfirmDialog.show(
      context,
      title: 'Place this order?',
      message: '${o.poNumber} will be sent to ${o.vendorName.isEmpty ? 'the vendor' : o.vendorName}.',
      confirmLabel: 'Place PO',
      icon: Icons.send_rounded,
    );
    if (ok && mounted) bloc.add(SendPurchaseOrderEvent(order: o));
  }

  Future<void> cancel(PurchaseOrderModel o) async {
    final ok = await ConfirmDialog.show(
      context,
      title: 'Cancel purchase order?',
      message: '${o.poNumber} will be cancelled. This can’t be undone.',
      confirmLabel: 'Cancel PO',
      cancelLabel: 'Keep',
      isDestructive: true,
      icon: Icons.block_rounded,
    );
    if (ok && mounted) bloc.add(CancelPurchaseOrderEvent(id: o.id));
  }

  /// "Receive goods" – a new GRN against this PO (its open lines prefilled).
  Future<void> receive(PurchaseOrderModel o) async {
    final saved = await Navigator.push<GrnSaveResult>(
      context,
      SlidePageRoute(
        page: BlocProvider(
          create: (context) => GrnBloc(),
          child: GrnCreateScreen(mode: GrnMode.purchaseOrder, initialPoId: o.id),
        ),
      ),
    );
    if (saved != null && mounted) {
      changed = true;
      load();
    }
  }

  bool _hasActions(PurchaseOrderModel o) =>
      o.status.canSend || o.status.canCancel || poCanBeReceived(o.status);

  @override
  Widget build(BuildContext context) {
    final d = detail;
    return BlocListener<PurchaseOrderBloc, PurchaseOrderState>(
      listener: onStateChanged,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) Navigator.pop(context, changed);
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              AppHeaderBar(
                title: d?.order.poNumber.isNotEmpty == true ? d!.order.poNumber : 'Purchase order',
                subtitle: d?.order.vendorName,
                onBack: () => Navigator.pop(context, changed),
              ),
              Expanded(child: body(d)),
              if (d != null && _hasActions(d.order)) actions(d.order),
            ],
          ),
        ),
      ),
    );
  }

  Widget body(PurchaseOrderDetailModel? d) {
    if (loading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }
    if (error != null || d == null) {
      return AppStateView(
        icon: Icons.cloud_off_rounded,
        iconColor: AppColors.error,
        title: 'Couldn\'t load the purchase order',
        message: error,
        actionLabel: 'Try again',
        onAction: load,
      );
    }
    final o = d.order;
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => Future.delayed(const Duration(milliseconds: 200), load),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          BillSectionCard(
            title: 'Order',
            icon: Icons.receipt_long_outlined,
            trailing: StatusPill(label: o.status.label, color: poStatusColor(o.status)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _row('Vendor', o.vendorName.isEmpty ? '—' : o.vendorName),
                _row('PO date', DateHelper.format(o.orderDate)),
                _row('Expected delivery', DateHelper.format(o.expectedDeliveryDate)),
                if (o.remarks.isNotEmpty) _row('Remarks', o.remarks),
                if (d.receiptCount > 0) _row('Goods receipts', '${d.receiptCount}'),
                if (d.invoiceCount > 0) _row('Purchase invoices', '${d.invoiceCount}'),
              ],
            ),
          ),
          AppSpacing.gapSm,
          BillSectionCard(
            title: 'Items',
            subtitle: '${d.lines.length} line${d.lines.length == 1 ? '' : 's'}',
            icon: Icons.inventory_2_outlined,
            child: Column(
              children: [
                for (int i = 0; i < d.lines.length; i++) ...[
                  if (i > 0) const Divider(height: AppSpacing.md, color: AppColors.divider),
                  _line(d.lines[i]),
                ],
              ],
            ),
          ),
          AppSpacing.gapSm,
          BillSectionCard(
            title: 'Total',
            icon: Icons.currency_rupee_rounded,
            child: _row('Total amount', Money.format(o.totalAmount), bold: true),
          ),
          AppSpacing.gapLg,
        ],
      ),
    );
  }

  Widget _line(PurchaseOrderLineModel l) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.itemCode.isEmpty ? l.itemName : '${l.itemCode} · ${l.itemName}',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                '${formatQty(l.orderedQty)} ${l.uomName} × ${Money.format(l.unitPrice)}'
                ' · GST ${formatQty(l.gstPct)}%'
                '${l.closedQty > 0 ? ' · received ${formatQty(l.closedQty)}' : ''}',
                style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
              ),
            ],
          ),
        ),
        Text(
          Money.format(l.lineAmount),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  Widget _row(String k, String v, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(k, style: const TextStyle(fontSize: 13, color: AppColors.iconDefault)),
        ),
        Expanded(
          child: Text(
            v,
            style: TextStyle(
              fontSize: bold ? 15 : 13,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );

  Widget actions(PurchaseOrderModel o) {
    final busy = sending || cancelling;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.sm),
        decoration: const BoxDecoration(
          color: AppColors.cardBackground,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            if (o.status.canCancel)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => cancel(o),
                  icon: cancelling
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.error),
                        )
                      : const Icon(Icons.block_rounded, color: AppColors.error),
                  label: const Text('Cancel PO', style: TextStyle(color: AppColors.error)),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    side: const BorderSide(color: AppColors.error),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                  ),
                ),
              ),
            if (o.status.canCancel && (o.status.canSend || poCanBeReceived(o.status)))
              AppSpacing.gapSm,
            if (poCanBeReceived(o.status))
              Expanded(
                child: AppPrimaryButton(
                  label: 'GRN',
                  icon: Icons.move_to_inbox_rounded,
                  onPressed: busy ? null : () => receive(o),
                ),
              ),
            if (o.status.canSend)
              Expanded(
                child: AppPrimaryButton(
                  label: 'Place PO',
                  icon: Icons.send_rounded,
                  isLoading: sending,
                  onPressed: busy ? null : () => send(o),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
