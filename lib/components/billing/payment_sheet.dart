import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pos_billing/components/animation_components/animated_entry.dart';
import 'package:pos_billing/components/billing/billing_sheet.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/helper/app_gradients.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/paytm_edc.dart';
import 'package:pos_billing/models/billing/bill_row.dart';

/// Collect payment (Billing) or pay a refund (Return Bill).
///
/// The bill can be split across modes (part cash, part UPI …). A newly ticked mode is
/// pre-filled with whatever is left (₹0 if nothing is left), and a single mode always covers
/// the whole amount. Removing a mode moves its amount to the active mode (the one last
/// ticked or edited), so the split still adds up. Confirm stays disabled until the modes add up to the total.
///
/// On a Paytm machine (Config.isForPaytmDevice), or with one connected over Bluetooth
/// (Config.isPaytmOnlineConnect), the same four modes are offered (refunds:
/// all four too, each working like Cash – no machine). Cash and Credit work as everywhere else; Card and UPI are taken on the
/// machine – its payment screen opens once for each, one after the other, and each is
/// recorded as what the machine reports. The bill is saved only after every Card / UPI
/// amount is paid. A paid amount can't be changed and the sheet can't be closed until the
/// bill is saved; a failed one can be tried again or switched to Cash.
///
///   final ok = await PaymentSheet.show(context, total: 540, onSubmit: (payments) async => …);
class PaymentSheet extends StatefulWidget {
  final double total;
  final bool isRefund;
  final Future<bool> Function(List<PaymentEntry> payments) onSubmit;

  const PaymentSheet({
    super.key,
    required this.total,
    required this.onSubmit,
    this.isRefund = false,
  });

  static Future<bool?> show(
    BuildContext context, {
    required double total,
    required Future<bool> Function(List<PaymentEntry> payments) onSubmit,
    bool isRefund = false,
  }) {
    return BillingSheet.show<bool>(
      context,
      expand: false,
      // on a Paytm machine the sheet closes itself (never mid-payment)
      dismissible: !PaytmEdc.enabled || isRefund,
      builder: (_) =>
          PaymentSheet(total: total, onSubmit: onSubmit, isRefund: isRefund),
    );
  }

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<PaymentSheet> {
  final List<PaymentMode> selected = [PaymentMode.cash];

  /// The mode the cashier last ticked, edited or filled – it receives the amount of a
  /// mode that gets removed.
  PaymentMode? active = PaymentMode.cash;
  final Map<PaymentMode, TextEditingController> amountControllers = {};
  final Map<PaymentMode, TextEditingController> refControllers = {};
  final TextEditingController cashReceivedController = TextEditingController();
  bool submitting = false;

  // Paytm machine (Card / UPI)
  bool get paytm => PaytmEdc.enabled && !widget.isRefund;
  final Map<PaymentMode, PaytmTxnResult> paytmPaid = {}; // the machine confirmed these
  final Map<PaymentMode, String> paytmErrors = {};
  final Map<PaymentMode, String> paytmPendingOrderIds = {}; // status unclear – check again
  PaymentMode? paytmBusyMode; // the machine's payment screen is open for this mode

  bool get paytmBusy => paytmBusyMode != null;

  /// Modes offered: the four web modes, for bills and refunds alike. Refunds never use
  /// the Paytm machine – every mode works like Cash there.
  List<PaymentMode> get modes =>
      const [PaymentMode.cash, PaymentMode.card, PaymentMode.upi, PaymentMode.credit];

  /// Card / UPI on a Paytm machine are taken on the machine.
  bool onMachine(PaymentMode m) => paytm && m.takenOnPaytmMachine;

  bool isPaid(PaymentMode m) => paytmPaid.containsKey(m);

  /// Money has been taken on the machine – the sheet can't be closed until the bill is saved.
  bool get locked => paytmPaid.isNotEmpty;

  /// The next Card / UPI amount still to be taken on the machine.
  PaymentMode? get nextMachineMode {
    for (final m in selected) {
      if (onMachine(m) && !isPaid(m) && amountOf(m) > 0) return m;
    }
    return null;
  }

  double get total => widget.total;

  @override
  void initState() {
    super.initState();
    for (final m in PaymentMode.values) {
      amountControllers[m] = TextEditingController();
      refControllers[m] = TextEditingController();
    }
    amountControllers[PaymentMode.cash]!.text = total.toStringAsFixed(2);
  }

  @override
  void dispose() {
    for (final c in [...amountControllers.values, ...refControllers.values]) {
      c.dispose();
    }
    cashReceivedController.dispose();
    super.dispose();
  }

  double amountOf(PaymentMode m) =>
      double.tryParse(amountControllers[m]!.text.trim()) ?? 0.0;

  double get assigned => selected.fold(0.0, (s, m) => s + amountOf(m));

  double get balance => BillingCalc.round2(total - assigned);

  bool get balanced => balance.abs() <= 0.01;

  /// Where the amount of a removed mode goes: the active mode, else the first mode left –
  /// never a mode already paid on the machine (Cash is added if nothing else can take it).
  PaymentMode _receiver() {
    final open = selected.where((m) => !isPaid(m)).toList();
    if (active != null && open.contains(active)) return active!;
    if (open.isNotEmpty) return open.first;
    selected.add(PaymentMode.cash);
    amountControllers[PaymentMode.cash]!.text = '0.00';
    return PaymentMode.cash;
  }

  void _clearPaytmState(PaymentMode m) {
    paytmErrors.remove(m);
    paytmPendingOrderIds.remove(m);
  }

  void toggle(PaymentMode mode) {
    if (paytmBusy || submitting) return;
    if (isPaid(mode)) {
      AppToast.warning(
        context,
        'This ${mode.label} payment is already done on the Paytm machine.',
      );
      return;
    }
    if (paytmPendingOrderIds.containsKey(mode)) {
      AppToast.warning(
        context,
        'Check the status of the ${mode.label} payment first – it may have gone through.',
      );
      return;
    }
    setState(() {
      _clearPaytmState(mode);
      if (selected.contains(mode)) {
        if (selected.length == 1) return; // keep at least one mode
        final moved = amountOf(mode);
        selected.remove(mode);
        amountControllers[mode]!.clear();
        refControllers[mode]!.clear();
        // Hand the removed amount to the active mode (or the first one left).
        final target = _receiver();
        active = target;
        if (moved > 0) {
          amountControllers[target]!.text = BillingCalc.round2(
            amountOf(target) + moved,
          ).toStringAsFixed(2);
        }
      } else if (onMachine(mode) &&
          selected.length == 1 &&
          selected.first == PaymentMode.cash &&
          amountOf(PaymentMode.cash) >= total - 0.01) {
        // Paytm machine: Card / UPI picked while Cash still holds the whole bill – it
        // takes the whole bill instead of Cash.
        selected
          ..clear()
          ..add(mode);
        amountControllers[PaymentMode.cash]!.clear();
        active = mode;
      } else {
        final already = selected.fold(0.0, (s, m) => s + amountOf(m));
        final left = BillingCalc.round2(total - already);
        selected.add(mode);
        active = mode;
        amountControllers[mode]!.text = (left < 0 ? 0 : left).toStringAsFixed(
          2,
        );
      }
      // A single mode always covers the whole amount.
      if (selected.length == 1 && !isPaid(selected.first)) {
        amountControllers[selected.first]!.text = total.toStringAsFixed(2);
      }
      // keep the modes in their fixed order
      selected.sort((a, b) => a.index.compareTo(b.index));
    });
  }

  /// A Card / UPI payment failed on the machine: move its amount to Cash.
  void switchToCash(PaymentMode mode) {
    if (paytmBusy || submitting || isPaid(mode)) return;
    setState(() {
      final moved = amountOf(mode);
      selected.remove(mode);
      amountControllers[mode]!.clear();
      refControllers[mode]!.clear();
      _clearPaytmState(mode);
      if (!selected.contains(PaymentMode.cash)) {
        selected.add(PaymentMode.cash);
        amountControllers[PaymentMode.cash]!.text = '0.00';
      }
      amountControllers[PaymentMode.cash]!.text = BillingCalc.round2(
        amountOf(PaymentMode.cash) + moved,
      ).toStringAsFixed(2);
      active = PaymentMode.cash;
      selected.sort((a, b) => a.index.compareTo(b.index));
    });
  }

  /// Opens the Paytm machine's payment screen for this mode's amount (Card or UPI only).
  Future<void> payOnMachine(PaymentMode mode) async {
    if (paytmBusy || submitting || isPaid(mode)) return;
    FocusScope.of(context).unfocus();
    final amount = BillingCalc.round2(amountOf(mode));
    if (amount <= 0) {
      AppToast.warning(context, 'Enter the ${mode.label} amount');
      return;
    }
    if (!balanced) {
      AppToast.warning(
        context,
        'Amounts must add up to ${Money.format(total)} first',
      );
      return;
    }
    if (paytmPendingOrderIds.containsKey(mode)) {
      AppToast.warning(
        context,
        'Check the status of the ${mode.label} payment first – it may have gone through.',
      );
      return;
    }
    setState(() {
      paytmBusyMode = mode;
      _clearPaytmState(mode);
    });
    final result = await PaytmEdc.pay(
      amount: amount,
      orderId: PaytmEdc.newOrderId(),
      payMode: PaytmEdc.payModeFor(card: mode == PaymentMode.card),
    );
    if (!mounted) return;
    _onPaytmResult(mode, result);
  }

  /// Asks the machine again about a payment whose status was unclear.
  Future<void> checkMachineStatus(PaymentMode mode) async {
    final orderId = paytmPendingOrderIds[mode];
    if (orderId == null || paytmBusy) return;
    setState(() => paytmBusyMode = mode);
    final result = await PaytmEdc.status(
      orderId,
      payMode: PaytmEdc.payModeFor(card: mode == PaymentMode.card),
    );
    if (!mounted) return;
    _onPaytmResult(mode, result);
  }

  void _onPaytmResult(PaymentMode mode, PaytmTxnResult result) {
    setState(() {
      paytmBusyMode = null;
      if (result.isSuccess) {
        paytmPaid[mode] = result;
        _clearPaytmState(mode);
      } else {
        paytmErrors[mode] = result.message;
        if (result.state == PaytmTxnState.pending) {
          paytmPendingOrderIds[mode] = result.orderId;
        } else {
          paytmPendingOrderIds.remove(mode);
        }
      }
    });
    // Paid: go on with the next Card / UPI amount, or save the bill once all are paid.
    if (result.isSuccess && balanced) {
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted) submit();
      });
    }
  }

  void close() {
    if (locked) {
      AppToast.warning(
        context,
        'A payment is done on the Paytm machine – finish the bill before closing.',
        title: 'Payment received',
      );
      return;
    }
    if (paytmBusy || submitting) return;
    Navigator.pop(context, false);
  }

  /// One tap: give the whole remaining balance to this mode.
  void fillRemaining(PaymentMode mode) {
    if (isPaid(mode)) return;
    final others = selected
        .where((m) => m != mode)
        .fold(0.0, (s, m) => s + amountOf(m));
    final left = BillingCalc.round2(total - others);
    setState(() {
      active = mode;
      amountControllers[mode]!.text = (left < 0 ? 0 : left).toStringAsFixed(2);
    });
  }

  Future<void> submit() async {
    if (!balanced || submitting || paytmBusy) return;
    final next = nextMachineMode;
    if (next != null) {
      payOnMachine(next); // take the Card / UPI amounts on the machine first
      return;
    }
    setState(() => submitting = true);
    final payments = selected
        .map(
          (m) => isPaid(m)
              ? PaymentEntry(
                  mode: m,
                  amount: amountOf(m),
                  reference: paytmPaid[m]!.txnId,
                  apiMode: paytmPaid[m]!.apiMode, // what the machine reports
                )
              : PaymentEntry(
                  mode: m,
                  amount: amountOf(m),
                  reference: refControllers[m]!.text,
                ),
        )
        .where((p) => p.amount > 0)
        .toList();
    final ok = await widget.onSubmit(payments);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final verb = widget.isRefund ? 'Refund' : 'Collect';
    final next = balanced ? nextMachineMode : null;
    final sheet = BillingSheet(
      title: widget.isRefund ? 'Refund to customer' : 'Collect payment',
      actionLabel: paytm ? 'Close' : null,
      onAction: paytm ? close : null,
      footer: AppPrimaryButton(
        label: !balanced
            ? 'Amounts must add up to ${Money.format(total)}'
            : next != null
            ? 'Pay ${Money.format(amountOf(next))} by ${next.label}'
            : locked
            ? 'Save bill · ${Money.format(total)} paid'
            : '$verb ${Money.format(total)}',
        icon: !balanced
            ? null
            : next != null
            ? Icons.contactless_rounded
            : (widget.isRefund
                  ? Icons.currency_rupee_rounded
                  : Icons.check_circle_rounded),
        isLoading: submitting || paytmBusy,
        onPressed: balanced && !paytmBusy ? submit : null,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AmountHero(
              label: widget.isRefund ? 'Amount to refund' : 'Amount to collect',
              amount: total,
            ),
            AppSpacing.gapMd,
            const _Caption('Payment mode'),
            AppSpacing.gapXs,
            Row(
              children: [
                for (int i = 0; i < modes.length; i++) ...[
                  if (i > 0) AppSpacing.gapXs,
                  Expanded(
                    child: _ModeTile(
                      mode: modes[i],
                      selected: selected.contains(modes[i]),
                      onTap: submitting || paytmBusy || isPaid(modes[i])
                          ? null
                          : () => toggle(modes[i]),
                    ),
                  ),
                ],
              ],
            ),
            AppSpacing.gapMd,
            for (final m in selected)
              AnimatedEntry(
                key: ValueKey(m),
                duration: const Duration(milliseconds: 300),
                offset: 0.15,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _ModeAmountCard(
                    mode: m,
                    amountController: amountControllers[m]!,
                    refController: refControllers[m]!,
                    // on the machine the reference comes from Paytm
                    showReference:
                        m.hasReference && !widget.isRefund && !onMachine(m),
                    showFill: selected.length > 1 && !isPaid(m),
                    onFill: () => fillRemaining(m),
                    onChanged: () => setState(() {
                      active = m;
                      paytmErrors.remove(m);
                    }),
                    enabled: !submitting && !paytmBusy && !isPaid(m),
                    footer: onMachine(m)
                        ? _PaytmStatus(
                            modeLabel: m.label,
                            busy: paytmBusyMode == m,
                            paid: paytmPaid[m],
                            error: paytmErrors[m],
                            canCheck: paytmPendingOrderIds.containsKey(m),
                            onRetry: () => payOnMachine(m),
                            onCheck: () => checkMachineStatus(m),
                            onSwitchToCash: () => switchToCash(m),
                          )
                        : null,
                  ),
                ),
              ),
            _BalanceLine(balance: balance),
            if (!widget.isRefund && selected.contains(PaymentMode.cash)) ...[
              AppSpacing.gapMd,
              _CashChange(
                controller: cashReceivedController,
                cashDue: amountOf(PaymentMode.cash),
                onChanged: () => setState(() {}),
              ),
            ],
          ],
        ),
      ),
    );
    if (!paytm) return sheet;
    // back button: never mid-payment, and not once the machine has taken money
    return PopScope(
      canPop: !locked && !paytmBusy && !submitting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: sheet,
    );
  }
}

class _Caption extends StatelessWidget {
  final String text;
  const _Caption(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: const TextStyle(
      fontSize: 11.5,
      letterSpacing: 0.6,
      color: AppColors.iconDefault,
      fontWeight: FontWeight.w700,
    ),
  );
}

class _AmountHero extends StatelessWidget {
  final String label;
  final double amount;

  const _AmountHero({required this.label, required this.amount});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        gradient: AppGradients.appBar,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textOnPrimary.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  Money.format(amount),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textOnPrimary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.textOnPrimary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
            child: const Icon(
              Icons.currency_rupee_rounded,
              color: AppColors.iconOnPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  final PaymentMode mode;
  final bool selected;
  final VoidCallback? onTap;

  const _ModeTile({required this.mode, required this.selected, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.accentLight : AppColors.cardBackground,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Column(
                children: [
                  Icon(
                    mode.icon,
                    size: 22,
                    color: selected ? AppColors.primary : AppColors.iconDefault,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    mode.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? AppColors.primary
                          : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              if (selected)
                const Positioned(
                  top: -6,
                  right: 6,
                  child: Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeAmountCard extends StatelessWidget {
  final PaymentMode mode;
  final TextEditingController amountController;
  final TextEditingController refController;
  final bool showReference;
  final bool showFill;
  final VoidCallback onFill;
  final VoidCallback onChanged;
  final bool enabled;
  final Widget? footer;

  const _ModeAmountCard({
    required this.mode,
    required this.amountController,
    required this.refController,
    required this.showReference,
    required this.showFill,
    required this.onFill,
    required this.onChanged,
    required this.enabled,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.navyLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(mode.icon, size: 18, color: AppColors.primary),
              ),
              AppSpacing.gapSm,
              Expanded(
                child: Text(
                  mode.label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (showFill)
                TextButton(
                  onPressed: enabled ? onFill : null,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                    ),
                    minimumSize: const Size(0, 30),
                  ),
                  child: const Text(
                    'Fill rest',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
              SizedBox(
                width: 120,
                child: TextField(
                  controller: amountController,
                  enabled: enabled,
                  textAlign: TextAlign.right,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d{0,2}'),
                    ),
                  ],
                  onChanged: (_) => onChanged(),
                  cursorColor: AppColors.inputCursor,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                  decoration: _boxDecoration(prefix: '₹ '),
                ),
              ),
            ],
          ),
          if (showReference) ...[
            AppSpacing.gapXs,
            TextField(
              controller: refController,
              enabled: enabled,
              cursorColor: AppColors.inputCursor,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.inputText,
              ),
              decoration: _boxDecoration(
                hint: '${mode.label} reference / transaction id (optional)',
              ),
            ),
          ],
          if (footer != null) ...[AppSpacing.gapXs, footer!],
        ],
      ),
    );
  }

  static InputDecoration _boxDecoration({String? prefix, String? hint}) =>
      InputDecoration(
        isDense: true,
        prefixText: prefix,
        prefixStyle: const TextStyle(
          fontSize: 14,
          color: AppColors.iconDefault,
          fontWeight: FontWeight.w600,
        ),
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13, color: AppColors.inputHint),
        filled: true,
        fillColor: AppColors.inputFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: const BorderSide(color: AppColors.inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: const BorderSide(color: AppColors.inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: const BorderSide(
            color: AppColors.inputBorderFocused,
            width: 1.4,
          ),
        ),
      );
}

class _BalanceLine extends StatelessWidget {
  final double balance;

  const _BalanceLine({required this.balance});

  @override
  Widget build(BuildContext context) {
    final ok = balance.abs() <= 0.01;
    final color = ok ? AppColors.success : AppColors.error;
    final text = ok
        ? 'Amounts match the total'
        : balance > 0
        ? '${Money.format(balance)} remaining'
        : '${Money.format(-balance)} over the total';
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
            size: 16,
            color: color,
          ),
          AppSpacing.gapXs,
          Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Cash tendered → change to give back. UI only (the API records the amount applied).
class _CashChange extends StatelessWidget {
  final TextEditingController controller;
  final double cashDue;
  final VoidCallback onChanged;

  const _CashChange({
    required this.controller,
    required this.cashDue,
    required this.onChanged,
  });

  List<double> get _suggestions {
    if (cashDue <= 0) return [];
    final set = <double>{cashDue.ceilToDouble()};
    for (final step in [50, 100, 500, 2000]) {
      set.add((cashDue / step).ceil() * step.toDouble());
    }
    return set.where((v) => v >= cashDue).toList()..sort();
  }

  @override
  Widget build(BuildContext context) {
    final received = double.tryParse(controller.text.trim());
    final change = received == null
        ? null
        : BillingCalc.round2(received - cashDue);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Caption('Cash received'),
          AppSpacing.gapXs,
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d{0,2}'),
                    ),
                  ],
                  onChanged: (_) => onChanged(),
                  cursorColor: AppColors.inputCursor,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: _ModeAmountCard._boxDecoration(
                    prefix: '₹ ',
                    hint: 'Optional',
                  ),
                ),
              ),
              AppSpacing.gapSm,
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'Change',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.inputHint,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    change == null
                        ? '—'
                        : (change < 0
                              ? 'Short ${Money.format(-change)}'
                              : Money.format(change)),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: change != null && change < 0
                          ? AppColors.error
                          : AppColors.success,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (_suggestions.isNotEmpty) ...[
            AppSpacing.gapXs,
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: _suggestions
                  .map(
                    (v) => ActionChip(
                      label: Text(Money.smart(v)),
                      labelStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.buttonSecondaryText,
                      ),
                      backgroundColor: AppColors.buttonSecondary,
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        controller.text = v.toStringAsFixed(
                          v == v.roundToDouble() ? 0 : 2,
                        );
                        onChanged();
                      },
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}

/// Paytm machine status under a Card / UPI amount: to pay / waiting / paid / failed.
/// A failed payment can be tried again or moved to Cash; an unclear one must be checked first.
class _PaytmStatus extends StatelessWidget {
  final String modeLabel;
  final bool busy;
  final PaytmTxnResult? paid;
  final String? error;
  final bool canCheck;
  final VoidCallback onRetry;
  final VoidCallback onCheck;
  final VoidCallback onSwitchToCash;

  const _PaytmStatus({
    required this.modeLabel,
    required this.busy,
    required this.paid,
    required this.error,
    required this.canCheck,
    required this.onRetry,
    required this.onCheck,
    required this.onSwitchToCash,
  });

  Widget _action(String label, VoidCallback onPressed) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: AppColors.primary,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      minimumSize: const Size(0, 30),
    ),
    child: Text(
      label,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final Color color;
    final IconData icon;
    final String text;
    if (busy) {
      color = AppColors.info;
      icon = Icons.hourglass_top_rounded;
      text = 'Waiting for the $modeLabel payment on the Paytm machine…';
    } else if (paid != null) {
      color = AppColors.success;
      icon = Icons.check_circle_rounded;
      text = 'Paid by ${paid!.apiMode} · Ref ${paid!.txnId}';
    } else if (error != null) {
      color = AppColors.error;
      icon = Icons.error_outline_rounded;
      text = error!;
    } else {
      color = AppColors.iconDefault;
      icon = Icons.contactless_rounded;
      text = 'Taken on the Paytm machine';
    }
    final failed = !busy && paid == null && error != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            children: [
              if (busy)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: color),
                )
              else
                Icon(icon, size: 16, color: color),
              AppSpacing.gapXs,
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color),
                ),
              ),
            ],
          ),
          if (failed)
            Wrap(
              spacing: AppSpacing.xs,
              children: canCheck
                  // an unclear payment may still go through – check it before charging again
                  ? [_action('Check status', onCheck)]
                  : [
                      _action('Try again', onRetry),
                      _action('Switch to cash', onSwitchToCash),
                    ],
            ),
        ],
      ),
    );
  }
}
