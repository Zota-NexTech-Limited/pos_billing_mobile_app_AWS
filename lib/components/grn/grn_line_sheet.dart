import 'package:flutter/material.dart';
import 'package:pos_billing/components/billing/qty_stepper.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/bottom_sheet_header.dart';
import 'package:pos_billing/components/dropdown_components/column_selector_dropdown.dart';
import 'package:pos_billing/components/text_field_components/field_label.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/date_helper.dart';
import 'package:pos_billing/helper/input_decorations.dart';
import 'package:pos_billing/helper/input_formatters.dart';
import 'package:pos_billing/models/grn/grn_models.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';
import 'package:pos_billing/repository/grn_repository.dart';

enum GrnLineAction { save, remove, split }

class GrnLineSheetResult {
  final GrnLineAction action;
  final GrnReceiveRow row;
  const GrnLineSheetResult(this.action, this.row);
}

/// Bottom sheet for one batch line of a GRN: quantity received, damaged / rejected, batch,
/// expiry and prices – everything the web "Edit Batch" panel + grid row holds.
///
///   final r = await GrnLineSheet.show(context, row: row, store: store);
class GrnLineSheet extends StatefulWidget {
  final GrnReceiveRow row; // a working copy – edited in place, returned on save
  final GrnStoreContext store;
  final bool canRemove;
  final double? openQty; // what is still left on the PO line for this row (null = no cap)

  const GrnLineSheet({
    super.key,
    required this.row,
    required this.store,
    required this.canRemove,
    required this.openQty,
  });

  static Future<GrnLineSheetResult?> show(
    BuildContext context, {
    required GrnReceiveRow row,
    required GrnStoreContext store,
    bool canRemove = false,
    double? openQty,
  }) {
    // edit a copy, so cancelling leaves the row untouched
    final copy = row.copy();
    return showModalBottomSheet<GrnLineSheetResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusXl)),
      ),
      builder: (_) => GrnLineSheet(
        row: copy,
        store: store,
        canRemove: canRemove,
        openQty: openQty,
      ),
    );
  }

  @override
  State<GrnLineSheet> createState() => _GrnLineSheetState();
}

class _GrnLineSheetState extends State<GrnLineSheet> {
  GrnReceiveRow get row => widget.row;

  late final TextEditingController batchCtrl = TextEditingController(text: row.batchNumber);
  late final TextEditingController mrpCtrl = TextEditingController(text: _s(row.mrp));
  late final TextEditingController rateCtrl = TextEditingController(text: _s(row.purchaseRate));
  late final TextEditingController gstCtrl = TextEditingController(text: _s(row.gstPct));
  late final TextEditingController ptrCtrl = TextEditingController(text: _s(row.ptr));
  late final TextEditingController ptsCtrl = TextEditingController(text: _s(row.pts));
  late final TextEditingController sellCtrl = TextEditingController(text: _s(row.sellingPrice));

  bool showErrors = false;

  static String _s(double? v) => v == null ? '' : formatQty(v);
  static double? _d(String v) => v.trim().isEmpty ? null : double.tryParse(v.trim());

  @override
  void dispose() {
    for (final c in [batchCtrl, mrpCtrl, rateCtrl, gstCtrl, ptrCtrl, ptsCtrl, sellCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> pickDate({required bool expiry}) async {
    final now = DateTime.now();
    final current = expiry ? row.expiryDate : row.mfgDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? (expiry ? DateTime(now.year + 1, now.month, now.day) : now),
      firstDate: expiry ? DateTime(now.year - 1) : DateTime(now.year - 10),
      lastDate: expiry ? DateTime(now.year + 15) : now,
      helpText: expiry ? 'Expiry date' : 'Manufacturing date',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      if (expiry) {
        row.expiryDate = picked;
      } else {
        row.mfgDate = picked;
      }
    });
  }

  void save(GrnLineAction action) {
    if (action == GrnLineAction.save && row.receiveQty > 0) {
      final missing =
          (!row.fromInvoice && row.batchNumber.trim().isEmpty) || row.expiryDate == null;
      final overMrp = GrnRepository.mrpCapError(row, widget.store);
      if (missing || overMrp != null) {
        setState(() => showErrors = true);
        return;
      }
    }
    Navigator.pop(context, GrnLineSheetResult(action, row));
  }

  @override
  Widget build(BuildContext context) {
    final uom = row.uomName;
    final overMrp = GrnRepository.mrpCapError(row, widget.store);
    final gstLabel = row.gstPct == null
        ? 'No GST rate'
        : row.gstMode == GrnGstMode.inter
        ? 'IGST ${formatQty(row.gstPct)}%'
        : 'CGST ${formatQty(row.gstPct! / 2)}% + SGST ${formatQty(row.gstPct! / 2)}%';

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: BottomSheetHeader(title: 'Receive item'),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (row.itemCode.isNotEmpty)
                      Text(
                        row.itemCode,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    Text(
                      row.itemName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (!row.standalone) ...[
                      const SizedBox(height: 4),
                      Text(
                        row.fromInvoice
                            ? 'Invoiced ${formatQty(row.ordered)} $uom'
                            : 'Ordered ${formatQty(row.ordered)} · Received earlier '
                                  '${formatQty(row.receivedBefore)} · Open '
                                  '${formatQty(widget.openQty ?? row.lineRemaining)} $uom',
                        style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
                      ),
                    ],
                    AppSpacing.gapMd,

                    // ── quantities
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const FieldLabel(label: 'Received qty', isRequired: true),
                              const SizedBox(height: 6),
                              QtyStepper(
                                value: row.receiveQty,
                                // an invoice line must be received (the API takes ≥ 1)
                                min: row.fromInvoice ? 1 : 0,
                                max: widget.openQty,
                                onChanged: (v) => setState(() {
                                  row.receiveQty = v;
                                  if (row.shortageQty > v) row.shortageQty = v.floorToDouble();
                                }),
                              ),
                            ],
                          ),
                        ),
                        AppSpacing.gapSm,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const FieldLabel(label: 'Unit'),
                              const SizedBox(height: 6),
                              if (row.standalone && row.uoms.length > 1)
                                AppDropdownSelector<PoUomOption>(
                                  value: row.uom ?? row.uoms.first,
                                  items: row.uoms,
                                  labelOf: (u) => u.uomName.isEmpty ? 'Unit' : u.uomName,
                                  width: 120,
                                  onSelected: (u) => setState(() => row.uom = u),
                                )
                              else
                                SizedBox(
                                  height: AppSpacing.fieldHeight,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      uom.isEmpty ? '—' : uom,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    AppSpacing.gapSm,
                    const FieldLabel(label: 'Damaged / rejected qty'),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        QtyStepper(
                          value: row.shortageQty,
                          min: 0,
                          max: row.receiveQty.floorToDouble(),
                          onChanged: (v) => setState(() => row.shortageQty = v.roundToDouble()),
                        ),
                        AppSpacing.gapSm,
                        const Expanded(
                          child: Text(
                            'Part of the received qty – recorded on the GRN, not added to stock',
                            style: TextStyle(fontSize: 11.5, color: AppColors.iconDefault),
                          ),
                        ),
                      ],
                    ),
                    AppSpacing.gapMd,

                    if (row.fromInvoice)
                      _InvoiceDetails(row: row, isWarehouse: widget.store.isWarehouse)
                    else ...[
                    // ── batch
                    const FieldLabel(label: 'Batch number', isRequired: true),
                    const SizedBox(height: 6),
                    TextField(
                      controller: batchCtrl,
                      textCapitalization: TextCapitalization.characters,
                      style: AppInputDecoration.inputText,
                      decoration: AppInputDecoration.build(
                        hint: 'e.g. B2401',
                        errorText: showErrors && row.batchNumber.trim().isEmpty
                            ? 'Enter the batch number'
                            : null,
                      ),
                      onChanged: (v) => setState(() => row.batchNumber = v),
                    ),
                    AppSpacing.gapSm,
                    Row(
                      children: [
                        Expanded(
                          child: _DateField(
                            label: 'Expiry date',
                            isRequired: true,
                            value: row.expiryDate,
                            error: showErrors && row.expiryDate == null ? 'Pick the expiry' : null,
                            onTap: () => pickDate(expiry: true),
                          ),
                        ),
                        AppSpacing.gapSm,
                        Expanded(
                          child: _DateField(
                            label: 'Mfg date',
                            value: row.mfgDate,
                            onTap: () => pickDate(expiry: false),
                            onClear: row.mfgDate == null
                                ? null
                                : () => setState(() => row.mfgDate = null),
                          ),
                        ),
                      ],
                    ),
                    AppSpacing.gapMd,

                    // ── prices
                    Row(
                      children: [
                        Expanded(
                          child: _numField(
                            'MRP',
                            mrpCtrl,
                            (v) => row.mrp = v,
                            prefix: '₹',
                          ),
                        ),
                        AppSpacing.gapSm,
                        Expanded(
                          child: _numField(
                            'Purchase rate',
                            rateCtrl,
                            (v) => row.purchaseRate = v,
                            prefix: '₹',
                            hint: 'Excl. GST',
                          ),
                        ),
                      ],
                    ),
                    AppSpacing.gapSm,
                    Row(
                      children: [
                        Expanded(child: _numField('PTR', ptrCtrl, (v) => row.ptr = v, prefix: '₹')),
                        AppSpacing.gapSm,
                        Expanded(child: _numField('PTS', ptsCtrl, (v) => row.pts = v, prefix: '₹')),
                      ],
                    ),
                    AppSpacing.gapSm,
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _numField('GST %', gstCtrl, (v) => row.gstPct = v, hint: '0'),
                        ),
                        AppSpacing.gapSm,
                        Expanded(
                          child: widget.store.isWarehouse
                              ? _readOnly(
                                  'Selling price',
                                  row.unitPrice == null ? '—' : Money.format(row.unitPrice!),
                                  'Rate + GST',
                                )
                              : _numField(
                                  'Selling price',
                                  sellCtrl,
                                  (v) => row.sellingPrice = v,
                                  prefix: '₹',
                                ),
                        ),
                      ],
                    ),
                    ],
                    if (overMrp != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        overMrp,
                        style: const TextStyle(fontSize: 12, color: AppColors.error),
                      ),
                    ],
                    AppSpacing.gapSm,
                    Container(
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
                                  gstLabel,
                                  style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  row.unitPrice == null
                                      ? 'Unit price —'
                                      : 'Unit price ${Money.format(row.unitPrice!)} (incl. GST)',
                                  style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            Money.format(row.lineTotal),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                    AppSpacing.gapMd,

                    // ── actions
                    Row(
                      children: [
                        if (widget.canRemove) ...[
                          _iconAction(
                            icon: Icons.delete_outline_rounded,
                            color: AppColors.error,
                            tooltip: 'Remove',
                            onTap: () => save(GrnLineAction.remove),
                          ),
                          AppSpacing.gapXs,
                        ],
                        if (!row.fromInvoice) ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => save(GrnLineAction.split),
                            icon: const Icon(Icons.call_split_rounded, color: AppColors.primary),
                            label: const Text(
                              'Add batch',
                              style: TextStyle(color: AppColors.primary),
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                              side: const BorderSide(color: AppColors.primary),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                              ),
                            ),
                          ),
                        ),
                        AppSpacing.gapSm,
                        ],
                        Expanded(
                          child: AppPrimaryButton(
                            label: 'Done',
                            icon: Icons.check_rounded,
                            onPressed: () => save(GrnLineAction.save),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _numField(
    String label,
    TextEditingController ctrl,
    void Function(double?) onValue, {
    String? prefix,
    String? hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label: label),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [AppInputFormatters.decimal],
          style: AppInputDecoration.inputText,
          decoration: AppInputDecoration.build(
            hint: hint,
            prefix: prefix == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(left: 12, right: 4),
                    child: Text(prefix, style: const TextStyle(fontSize: 14)),
                  ),
          ).copyWith(prefixIconConstraints: const BoxConstraints()),
          onChanged: (v) => setState(() => onValue(_d(v))),
        ),
      ],
    );
  }

  Widget _readOnly(String label, String value, String hint) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FieldLabel(label: label),
      const SizedBox(height: 6),
      Container(
        height: AppSpacing.fieldHeight + 2,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: AppColors.inputFillDisabled,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.inputBorder),
        ),
        child: Text(
          '$value  ·  $hint',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13, color: AppColors.iconDefault),
        ),
      ),
    ],
  );

  Widget _iconAction({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) => Tooltip(
    message: tooltip,
    child: SizedBox(
      width: 50,
      height: 50,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          side: BorderSide(color: color),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
        ),
        child: Icon(icon, color: color),
      ),
    ),
  );
}

/// Tappable date box: "Expiry date *  [ 12 Mar 2027  📅 ]".
class _DateField extends StatelessWidget {
  final String label;
  final bool isRequired;
  final DateTime? value;
  final String? error;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
    this.isRequired = false,
    this.error,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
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
              errorText: error,
              suffix: onClear != null
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: onClear,
                    )
                  : const Icon(Icons.calendar_today_rounded, size: 18),
            ),
            child: Text(
              value == null ? 'Select' : DateHelper.format(value),
              style: TextStyle(
                fontSize: 14,
                color: value == null ? AppColors.inputHint : AppColors.inputText,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Read-only batch and prices of a sales-invoice line – they travel with the goods from the
/// supplying store and can't be changed on this receipt.
class _InvoiceDetails extends StatelessWidget {
  final GrnReceiveRow row;
  final bool isWarehouse;

  const _InvoiceDetails({required this.row, required this.isWarehouse});

  @override
  Widget build(BuildContext context) {
    String money(double? v) => v == null ? '—' : Money.format(v);
    final selling = isWarehouse ? row.unitPrice : row.sellingPrice;
    final items = <(String, String)>[
      ('Batch', row.batchNumber.isEmpty ? '—' : row.batchNumber),
      ('Expiry', row.expiryDate == null ? '—' : DateHelper.format(row.expiryDate)),
      ('MRP', money(row.mrp)),
      ('Purchase rate', money(row.purchaseRate)),
      if (row.ptr != null) ('PTR', money(row.ptr)),
      if (row.pts != null) ('PTS', money(row.pts)),
      ('Selling price', money(selling)),
      ('GST', row.gstPct == null ? '—' : '${formatQty(row.gstPct)}%'),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.inputFillDisabled,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.inputBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.lock_outline_rounded, size: 16, color: AppColors.iconDefault),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'From the sales invoice – batch and prices can’t be changed',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.iconDefault,
                  ),
                ),
              ),
            ],
          ),
          AppSpacing.gapXs,
          for (final (k, v) in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(k, style: const TextStyle(fontSize: 13, color: AppColors.iconDefault)),
                  ),
                  Expanded(
                    child: Text(
                      v,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: k == 'Expiry' && row.expiryDate == null
                            ? AppColors.error
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
