import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pos_billing/components/animation_components/animated_entry.dart';
import 'package:pos_billing/components/billing/billing_sheet.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/helper/app_gradients.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/billing/bill_row.dart';

/// Collect payment (Billing) or pay a refund (Return Bill).
///
/// The bill can be split across modes (part cash, part UPI …). A newly ticked mode is
/// pre-filled with whatever is left (₹0 if nothing is left), and a single mode always covers
/// the whole amount. Removing a mode moves its amount to the active mode (the one last
/// ticked or edited), so the split still adds up. Confirm stays disabled until the modes add up to the total.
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

  void toggle(PaymentMode mode) {
    setState(() {
      if (selected.contains(mode)) {
        if (selected.length == 1) return; // keep at least one mode
        final moved = amountOf(mode);
        selected.remove(mode);
        amountControllers[mode]!.clear();
        refControllers[mode]!.clear();
        // Hand the removed amount to the active mode (or the first one left).
        final target = (active != null && selected.contains(active))
            ? active!
            : selected.first;
        active = target;
        if (moved > 0) {
          amountControllers[target]!.text = BillingCalc.round2(
            amountOf(target) + moved,
          ).toStringAsFixed(2);
        }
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
      if (selected.length == 1) {
        amountControllers[selected.first]!.text = total.toStringAsFixed(2);
      }
      // keep the modes in their fixed order
      selected.sort((a, b) => a.index.compareTo(b.index));
    });
  }

  /// One tap: give the whole remaining balance to this mode.
  void fillRemaining(PaymentMode mode) {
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
    if (!balanced || submitting) return;
    setState(() => submitting = true);
    final payments = selected
        .map(
          (m) => PaymentEntry(
            mode: m,
            amount: amountOf(m),
            reference: refControllers[m]!.text,
          ),
        )
        .where((p) => p.amount > 0)
        .toList();
    bool ok = false;
    try {
      ok = await widget.onSubmit(payments);
    } catch (e, st) {
      // A thrown error (network, parsing …) must not leave the sheet stuck on a spinner.
      debugPrint('PaymentSheet submit failed: $e\n$st');
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              widget.isRefund ? 'Could not record the refund. Please try again.' : 'Could not record the payment. Please try again.',
            ),
          ),
        );
      }
    }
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
    return BillingSheet(
      title: widget.isRefund ? 'Refund to customer' : 'Collect payment',
      footer: AppPrimaryButton(
        label: balanced
            ? '$verb ${Money.format(total)}'
            : 'Amounts must add up to ${Money.format(total)}',
        icon: balanced
            ? (widget.isRefund
                  ? Icons.currency_rupee_rounded
                  : Icons.check_circle_rounded)
            : null,
        isLoading: submitting,
        onPressed: balanced ? submit : null,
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
                for (int i = 0; i < PaymentMode.values.length; i++) ...[
                  if (i > 0) AppSpacing.gapXs,
                  Expanded(
                    child: _ModeTile(
                      mode: PaymentMode.values[i],
                      selected: selected.contains(PaymentMode.values[i]),
                      onTap: submitting
                          ? null
                          : () => toggle(PaymentMode.values[i]),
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
                    showReference: m.hasReference && !widget.isRefund,
                    showFill: selected.length > 1,
                    onFill: () => fillRemaining(m),
                    onChanged: () => setState(() => active = m),
                    enabled: !submitting,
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

  const _ModeAmountCard({
    required this.mode,
    required this.amountController,
    required this.refController,
    required this.showReference,
    required this.showFill,
    required this.onFill,
    required this.onChanged,
    required this.enabled,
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
