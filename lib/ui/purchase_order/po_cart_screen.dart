import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/purchase_order/purchase_order_bloc/purchase_order_bloc.dart';
import 'package:pos_billing/components/animation_components/slide_page_route.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/app_bars/header_action_button.dart';
import 'package:pos_billing/components/billing/bill_bottom_bar.dart';
import 'package:pos_billing/components/billing/qty_stepper.dart';
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/components/common/confirm_dialog.dart';
import 'package:pos_billing/components/dropdown_components/column_selector_dropdown.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/input_decorations.dart';
import 'package:pos_billing/helper/input_formatters.dart';
import 'package:pos_billing/helper/po_cart_store.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';
import 'package:pos_billing/ui/purchase_order/po_item_picker_screen.dart';
import 'package:pos_billing/ui/purchase_order/po_vendor_screen.dart';

/// Step 2 – the cart, which is the PO draft. Quantity, unit and purchase rate can be changed
/// per line; the next step is selecting the vendor.
class PoCartScreen extends StatefulWidget {
  const PoCartScreen({super.key});

  @override
  State<PoCartScreen> createState() => _PoCartScreenState();
}

class _PoCartScreenState extends State<PoCartScreen> {
  final PoCartStore cart = PoCartStore.instance;
  final Map<String, TextEditingController> priceControllers = {};

  @override
  void initState() {
    super.initState();
    cart.addListener(onCartChanged);
    cart.ensureLoaded();
  }

  @override
  void dispose() {
    cart.removeListener(onCartChanged);
    for (final c in priceControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void onCartChanged() {
    if (mounted) setState(() {});
  }

  TextEditingController priceController(PoCartItem line) {
    return priceControllers.putIfAbsent(
      line.itemId,
      () => TextEditingController(
        text: line.unitPrice == 0 ? '' : line.unitPrice.toStringAsFixed(2),
      ),
    );
  }

  Future<void> clearCart() async {
    final ok = await ConfirmDialog.show(
      context,
      title: 'Clear cart?',
      message: 'All ${cart.count} items will be removed from this draft.',
      confirmLabel: 'Clear',
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (ok) cart.clear();
  }

  Future<void> addItems() async {
    final placed = await Navigator.push<bool>(
      context,
      SlidePageRoute(
        page: BlocProvider(
          create: (context) => PurchaseOrderBloc(),
          child: const PoItemPickerScreen(),
        ),
      ),
    );
    if (placed == true && mounted) Navigator.pop(context, true);
  }

  Future<void> selectVendor() async {
    FocusScope.of(context).unfocus();
    final placed = await Navigator.push<bool>(
      context,
      SlidePageRoute(
        page: BlocProvider(
          create: (context) => PurchaseOrderBloc(),
          child: const PoVendorScreen(),
        ),
      ),
    );
    if (placed == true && mounted) Navigator.pop(context, true);
  }

  int get zeroPriceCount => cart.items.where((i) => i.unitPrice <= 0).length;

  @override
  Widget build(BuildContext context) {
    final items = cart.items;
    final qty = items.fold<double>(0, (s, i) => s + i.quantity);
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          children: [
            AppHeaderBar(
              title: 'Cart (draft)',
              subtitle: '${items.length} item${items.length == 1 ? '' : 's'} · not sent yet',
              onBack: () => Navigator.pop(context),
              actions: [
                HeaderActionButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Add items',
                  filled: true,
                  onTap: addItems,
                ),
                if (items.isNotEmpty)
                  HeaderActionButton(
                    icon: Icons.delete_outline_rounded,
                    tooltip: 'Clear cart',
                    onTap: clearCart,
                  ),
              ],
            ),
            Expanded(
              child: items.isEmpty
                  ? AppStateView(
                      icon: Icons.shopping_cart_outlined,
                      title: 'Your cart is empty',
                      message: 'Add items below their min level, or search any item.',
                      actionLabel: 'Add items',
                      onAction: addItems,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.md,
                        AppSpacing.md,
                        AppSpacing.lg,
                      ),
                      itemCount: items.length + (zeroPriceCount > 0 ? 1 : 0),
                      separatorBuilder: (_, _) => AppSpacing.gapSm,
                      itemBuilder: (context, i) {
                        if (zeroPriceCount > 0) {
                          if (i == 0) return zeroPriceNote();
                          i--;
                        }
                        return lineCard(items[i]);
                      },
                    ),
            ),
            if (items.isNotEmpty)
              BillBottomBar(
                caption: 'Total',
                amount: cart.total,
                subtitle:
                    '${items.length} items · ${formatQty(qty)} qty · GST ${Money.format(cart.totalTax)}',
                primaryLabel: 'Select vendor',
                primaryIcon: Icons.storefront_rounded,
                onPrimary: selectVendor,
              ),
          ],
        ),
      ),
    );
  }

  Widget zeroPriceNote() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.goldLight,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.tertiary),
          AppSpacing.gapXs,
          Expanded(
            child: Text(
              '$zeroPriceCount item${zeroPriceCount == 1 ? ' has' : 's have'} no purchase rate. '
              'Enter it below, or the PO goes out at ₹0 for ${zeroPriceCount == 1 ? 'it' : 'them'}.',
              style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget lineCard(PoCartItem line) {
    final uom = line.uomName;
    return Container(
      padding: AppSpacing.card,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.itemCode,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      line.itemName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Avail ${formatQty(line.availInUom)} · '
                      'Min ${formatQty(line.minInUom)} · '
                      'Max ${formatQty(line.maxInUom)} $uom',
                      style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.close_rounded, color: AppColors.iconDefault),
                onPressed: () {
                  priceControllers.remove(line.itemId)?.dispose();
                  cart.remove(line.itemId);
                },
              ),
            ],
          ),
          AppSpacing.gapSm,
          Row(
            children: [
              QtyStepper(
                value: line.quantity,
                min: 1,
                compact: true,
                onChanged: (v) {
                  line.quantity = v;
                  cart.updated();
                },
              ),
              AppSpacing.gapXs,
              if (line.uoms.length > 1)
                AppDropdownSelector<PoUomOption>(
                  value: line.uom ?? line.uoms.first,
                  items: line.uoms,
                  labelOf: (u) => u.uomName.isEmpty ? 'Unit' : u.uomName,
                  width: 96,
                  onSelected: (u) {
                    line.uom = u;
                    cart.updated();
                  },
                )
              else
                Text(
                  uom,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              AppSpacing.gapXs,
              Expanded(
                child: SizedBox(
                  height: AppSpacing.fieldHeight,
                  child: TextField(
                    controller: priceController(line),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [AppInputFormatters.decimal],
                    style: AppInputDecoration.inputText,
                    decoration: AppInputDecoration.build(
                      hint: 'Rate',
                      prefix: const Padding(
                        padding: EdgeInsets.only(left: 12, right: 4),
                        child: Text('₹', style: TextStyle(fontSize: 14)),
                      ),
                    ).copyWith(prefixIconConstraints: const BoxConstraints()),
                    onChanged: (v) {
                      line.unitPrice = double.tryParse(v) ?? 0;
                      cart.updated();
                    },
                  ),
                ),
              ),
            ],
          ),
          AppSpacing.gapXs,
          Row(
            children: [
              Text(
                'GST ${formatQty(line.gstPct)}%',
                style: const TextStyle(fontSize: 12, color: AppColors.iconDefault),
              ),
              const Spacer(),
              Text(
                Money.format(line.total),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
