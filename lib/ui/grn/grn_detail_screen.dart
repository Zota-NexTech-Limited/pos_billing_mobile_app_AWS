import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/grn/grn_bloc/grn_bloc.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/billing/bill_section_card.dart';
import 'package:pos_billing/components/billing/qty_stepper.dart';
import 'package:pos_billing/components/billing/status_pill.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/components/common/confirm_dialog.dart';
import 'package:pos_billing/components/grn/grn_card.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/date_helper.dart';
import 'package:pos_billing/models/grn/grn_models.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';

/// One goods receipt: header, batch lines and total. A DRAFT receipt (inter-store, drafted
/// from the supplier's sales invoice) can be confirmed – with the quantities that actually
/// arrived – or voided, same as web.
class GrnDetailScreen extends StatefulWidget {
  final String id;
  const GrnDetailScreen({super.key, required this.id});

  @override
  State<GrnDetailScreen> createState() => _GrnDetailScreenState();
}

class _GrnDetailScreenState extends State<GrnDetailScreen> {
  late GrnBloc bloc;
  GrnDetailModel? detail;
  bool loading = true;
  String? error;
  bool confirming = false;
  bool voiding = false;
  bool changed = false;
  final Map<String, double> qtyByLine = {};

  @override
  void initState() {
    super.initState();
    bloc = BlocProvider.of<GrnBloc>(context);
    load();
  }

  void load() => bloc.add(GetGrnDetailEvent(id: widget.id));

  void onStateChanged(BuildContext context, GrnState state) {
    if (state is GetGrnDetailLoadingState) {
      setState(() {
        loading = detail == null;
        error = null;
      });
    } else if (state is GetGrnDetailSuccessState) {
      setState(() {
        detail = state.detail;
        loading = false;
        qtyByLine
          ..clear()
          ..addAll({for (final l in state.detail.lines) l.id: l.quantity});
      });
    } else if (state is GetGrnDetailFailedState) {
      setState(() {
        loading = false;
        error = state.message;
      });
    } else if (state is ConfirmGrnDraftLoadingState) {
      setState(() => confirming = true);
    } else if (state is ConfirmGrnDraftSuccessState) {
      setState(() {
        confirming = false;
        changed = true;
      });
      if (state.warnings.isEmpty) {
        AppToast.success(context, 'Goods receipt saved');
      } else {
        AppToast.warning(context, state.warnings.join('\n'), title: 'Please check');
      }
      load();
    } else if (state is ConfirmGrnDraftFailedState) {
      setState(() => confirming = false);
      AppToast.error(context, state.message);
    } else if (state is VoidGrnLoadingState) {
      setState(() => voiding = true);
    } else if (state is VoidGrnSuccessState) {
      setState(() {
        voiding = false;
        changed = true;
      });
      AppToast.success(context, 'Goods receipt voided');
      load();
    } else if (state is VoidGrnFailedState) {
      setState(() => voiding = false);
      AppToast.error(context, state.message);
    }
  }

  Future<void> confirmDraft(GrnDetailModel d) async {
    final ok = await ConfirmDialog.show(
      context,
      title: 'Confirm this receipt?',
      message: 'The quantities shown will be added to stock.',
      confirmLabel: 'Confirm',
      icon: Icons.move_to_inbox_rounded,
    );
    if (ok && mounted) {
      bloc.add(ConfirmGrnDraftEvent(detail: d, qtyByLine: Map.of(qtyByLine)));
    }
  }

  Future<void> voidDraft(GrnModel g) async {
    final ok = await ConfirmDialog.show(
      context,
      title: 'Void goods receipt?',
      message: '${g.prNumber} will be discarded. This can’t be undone.',
      confirmLabel: 'Void',
      cancelLabel: 'Keep',
      isDestructive: true,
      icon: Icons.block_rounded,
    );
    if (ok && mounted) bloc.add(VoidGrnEvent(id: g.id));
  }

  @override
  Widget build(BuildContext context) {
    final d = detail;
    final isDraft = d?.grn.status == GrnStatus.draft;
    return BlocListener<GrnBloc, GrnState>(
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
                title: d?.grn.prNumber.isNotEmpty == true ? d!.grn.prNumber : 'Goods receipt',
                subtitle: d?.grn.vendorName,
                onBack: () => Navigator.pop(context, changed),
              ),
              Expanded(child: body(d)),
              if (d != null && isDraft) actions(d),
            ],
          ),
        ),
      ),
    );
  }

  Widget body(GrnDetailModel? d) {
    if (loading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }
    if (error != null || d == null) {
      return AppStateView(
        icon: Icons.cloud_off_rounded,
        iconColor: AppColors.error,
        title: 'Couldn\'t load the goods receipt',
        message: error,
        actionLabel: 'Try again',
        onAction: load,
      );
    }
    final g = d.grn;
    final isDraft = g.status == GrnStatus.draft;
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => Future.delayed(const Duration(milliseconds: 200), load),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          BillSectionCard(
            title: 'Receipt',
            icon: Icons.move_to_inbox_outlined,
            trailing: StatusPill(label: g.status.label, color: grnStatusColor(g.status)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _row('Vendor', g.vendorName.isEmpty ? '—' : g.vendorName),
                _row(
                  'Purchase order',
                  g.poNumber.isNotEmpty
                      ? g.poNumber
                      : (g.sourceWarehouseId.isNotEmpty ? 'Store transfer' : 'Without PO'),
                ),
                _row('Receipt date', DateHelper.format(g.receiptDate)),
                if (g.vendorDeliveryNumber.isNotEmpty)
                  _row('Vendor delivery no.', g.vendorDeliveryNumber),
                if (g.remarks.isNotEmpty) _row('Remarks', g.remarks),
                _row('Created', BillDateFormat.dateTime(g.created)),
              ],
            ),
          ),
          if (isDraft) ...[
            AppSpacing.gapSm,
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.accentLight,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 20),
                  AppSpacing.gapXs,
                  Expanded(
                    child: Text(
                      'Draft from the supplier’s sales invoice. Check the quantities that '
                      'arrived, then confirm to add them to stock.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ],
          AppSpacing.gapSm,
          BillSectionCard(
            title: 'Items',
            subtitle: '${d.lines.length} line${d.lines.length == 1 ? '' : 's'}',
            icon: Icons.inventory_2_outlined,
            child: Column(
              children: [
                for (int i = 0; i < d.lines.length; i++) ...[
                  if (i > 0) const Divider(height: AppSpacing.md, color: AppColors.divider),
                  _line(d.lines[i], editable: isDraft),
                ],
              ],
            ),
          ),
          AppSpacing.gapSm,
          BillSectionCard(
            title: 'Total',
            icon: Icons.currency_rupee_rounded,
            child: _row('Total amount', Money.format(d.total), bold: true),
          ),
          AppSpacing.gapLg,
        ],
      ),
    );
  }

  Widget _line(GrnLineModel l, {required bool editable}) {
    final meta = [
      if (l.batchNumber.isNotEmpty) 'Batch ${l.batchNumber}',
      if (l.expiryDate != null) 'Exp ${BillDateFormat.expiry(l.expiryDate)}',
      if (l.mrp != null) 'MRP ${Money.format(l.mrp!)}',
    ].join(' · ');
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
                '${formatQty(l.shownQty)} ${l.uomName}'
                '${l.unitPrice == null ? '' : ' × ${Money.format(l.unitPrice!)}'}'
                ' · GST ${formatQty(l.gstPct)}%'
                '${l.rejectedQty > 0 ? ' · rejected ${formatQty(l.rejectedQty)}' : ''}',
                style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
              ),
              if (meta.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(meta, style: const TextStyle(fontSize: 12, color: AppColors.iconDefault)),
              ],
              if (editable) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Text(
                      'Received',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    AppSpacing.gapXs,
                    QtyStepper(
                      value: qtyByLine[l.id] ?? l.quantity,
                      min: 0,
                      max: l.quantity,
                      compact: true,
                      onChanged: (v) => setState(() => qtyByLine[l.id] = v),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        Text(
          Money.format(l.total),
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

  Widget actions(GrnDetailModel d) {
    final busy = confirming || voiding;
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
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : () => voidDraft(d.grn),
                icon: voiding
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.error),
                      )
                    : const Icon(Icons.block_rounded, color: AppColors.error),
                label: const Text('Void', style: TextStyle(color: AppColors.error)),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  side: const BorderSide(color: AppColors.error),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                ),
              ),
            ),
            AppSpacing.gapSm,
            Expanded(
              child: AppPrimaryButton(
                label: 'Confirm',
                icon: Icons.check_rounded,
                isLoading: confirming,
                onPressed: busy ? null : () => confirmDraft(d),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
