import 'package:flutter/material.dart';
import 'package:pos_billing/components/billing/qty_stepper.dart';
import 'package:pos_billing/components/common/app_primary_button.dart';
import 'package:pos_billing/components/common/bottom_sheet_header.dart';
import 'package:pos_billing/components/dropdown_components/column_selector_dropdown.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/input_decorations.dart';
import 'package:pos_billing/helper/input_formatters.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';

enum PoCartSheetAction { save, remove }

class PoCartSheetResult {
  final PoCartSheetAction action;
  final PoCartItem line;
  const PoCartSheetResult(this.action, this.line);
}

/// Bottom sheet shown when an item is added to (or edited in) the PO cart: quantity, unit and
/// an optional rate, with the item's stock / min / max for reference.
///
///   final r = await PoAddToCartSheet.show(context, line: PoCartItem.fromCatalog(item));
class PoAddToCartSheet extends StatefulWidget {
  final PoCartItem line; // a working copy – edited in place, returned on save
  final bool inCart;

  const PoAddToCartSheet({super.key, required this.line, required this.inCart});

  static Future<PoCartSheetResult?> show(
    BuildContext context, {
    required PoCartItem line,
    bool inCart = false,
  }) {
    // edit a copy, so cancelling leaves the cart line untouched
    final copy = PoCartItem.fromJson(line.toJson());
    return showModalBottomSheet<PoCartSheetResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusXl)),
      ),
      builder: (_) => PoAddToCartSheet(line: copy, inCart: inCart),
    );
  }

  @override
  State<PoAddToCartSheet> createState() => _PoAddToCartSheetState();
}

class _PoAddToCartSheetState extends State<PoAddToCartSheet> {
  late final TextEditingController rateController = TextEditingController(
    text: widget.line.unitPrice == 0 ? '' : widget.line.unitPrice.toStringAsFixed(2),
  );

  PoCartItem get line => widget.line;

  @override
  void dispose() {
    rateController.dispose();
    super.dispose();
  }

  /// Order up to max in the selected unit (rounded up), or null without a max.
  double? get suggested {
    if (line.maxBase == null) return null;
    final need = line.maxBase! - (line.availBase ?? 0);
    if (need <= 0) return null;
    return (line.uom?.fromBase(need) ?? need).ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final uom = line.uomName;
    final s = suggested;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BottomSheetHeader(title: widget.inCart ? 'Edit cart item' : 'Add to cart'),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.itemCode,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      line.itemName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Available ${formatQty(line.availInUom)} · Min ${formatQty(line.minInUom)} · '
                      'Max ${formatQty(line.maxInUom)} $uom',
                      style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
                    ),
                    AppSpacing.gapMd,
                    const Text(
                      'Quantity',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        QtyStepper(
                          value: line.quantity,
                          min: 1,
                          onChanged: (v) => setState(() => line.quantity = v),
                        ),
                        AppSpacing.gapXs,
                        if (line.uoms.length > 1)
                          AppDropdownSelector<PoUomOption>(
                            value: line.uom ?? line.uoms.first,
                            items: line.uoms,
                            labelOf: (u) => u.uomName.isEmpty ? 'Unit' : u.uomName,
                            width: 110,
                            onSelected: (u) => setState(() => line.uom = u),
                          )
                        else
                          Text(uom, style: const TextStyle(fontWeight: FontWeight.w600)),
                      ],
                    ),
                    if (s != null && s != line.quantity) ...[
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () => setState(() => line.quantity = s),
                        child: Text(
                          'Suggested (up to max): ${formatQty(s)} $uom – tap to use',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    AppSpacing.gapMd,
                    const Text(
                      'Rate (optional)',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: rateController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [AppInputFormatters.decimal],
                      style: AppInputDecoration.inputText,
                      decoration: AppInputDecoration.build(
                        hint: 'Purchase rate per $uom',
                        prefix: const Padding(
                          padding: EdgeInsets.only(left: 12, right: 4),
                          child: Text('₹', style: TextStyle(fontSize: 14)),
                        ),
                      ).copyWith(prefixIconConstraints: const BoxConstraints()),
                      onChanged: (v) => setState(() => line.unitPrice = double.tryParse(v) ?? 0),
                    ),
                    AppSpacing.gapSm,
                    Row(
                      children: [
                        Text(
                          'GST ${formatQty(line.gstPct)}%',
                          style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
                        ),
                        const Spacer(),
                        Text(
                          Money.format(line.total),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    AppSpacing.gapMd,
                    Row(
                      children: [
                        if (widget.inCart) ...[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => Navigator.pop(
                                context,
                                PoCartSheetResult(PoCartSheetAction.remove, line),
                              ),
                              icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                              label: const Text('Remove', style: TextStyle(color: AppColors.error)),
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
                        ],
                        Expanded(
                          child: AppPrimaryButton(
                            label: widget.inCart ? 'Update' : 'Add to cart',
                            icon: widget.inCart ? Icons.check_rounded : Icons.add_shopping_cart_rounded,
                            onPressed: line.quantity <= 0
                                ? null
                                : () => Navigator.pop(
                                    context,
                                    PoCartSheetResult(PoCartSheetAction.save, line),
                                  ),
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
}
