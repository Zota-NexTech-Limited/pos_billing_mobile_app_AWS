import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';

/// One item as a tile – like a product card in e-commerce:
///
///   PARA500  Paracetamol 500mg                         [ + Add ]
///   ┌ Available ┐ ┌   Min   ┐ ┌   Max   ┐
///   │ 4 Strip   │ │ 10 Strip│ │ 30 Strip│
///   Below min · Already on order
///
/// Stock, min and max are all shown in the item's purchasing unit.
class PoItemTile extends StatelessWidget {
  final PoCatalogItem item;
  final bool inCart;
  final double? cartQty; // quantity in the cart (shown on the button)
  final VoidCallback? onAdd; // opens the quantity sheet
  final VoidCallback? onEdit; // in the cart: change quantity / unit / rate, or remove

  const PoItemTile({
    super.key,
    required this.item,
    required this.inCart,
    this.cartQty,
    this.onAdd,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final uom = item.uomName;
    final noUnit = item.purchaseUom == null;
    final blocked = noUnit || item.fromHub;
    return Container(
      padding: AppSpacing.card,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(
          color: inCart ? AppColors.primaryCardBorder : AppColors.border,
          width: inCart ? 1.4 : 1,
        ),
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
                      item.item.itemCode,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.item.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              AppSpacing.gapXs,
              _AddButton(
                inCart: inCart,
                cartLabel: cartQty == null ? 'In cart' : '${formatQty(cartQty)} $uom'.trim(),
                enabled: !blocked,
                onTap: inCart ? onEdit : onAdd,
              ),
            ],
          ),
          AppSpacing.gapSm,
          Row(
            children: [
              Expanded(
                child: _Figure(
                  label: 'Available',
                  value: item.availInUom,
                  uom: uom,
                  highlight: item.isBelowMin ? AppColors.error : null,
                ),
              ),
              AppSpacing.gapXs,
              Expanded(
                child: _Figure(
                  label: 'Min',
                  value: item.hasRule || item.minBase != null ? item.minInUom : null,
                  uom: uom,
                ),
              ),
              AppSpacing.gapXs,
              Expanded(
                child: _Figure(
                  label: 'Max',
                  value: item.hasRule || item.maxBase != null ? item.maxInUom : null,
                  uom: uom,
                ),
              ),
            ],
          ),
          if (item.isBelowMin || item.alreadyOnOrder || blocked || !item.hasRule) ...[
            AppSpacing.gapXs,
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: [
                if (item.isBelowMin) const _Tag('Below min', AppColors.error),
                if (item.alreadyOnOrder) const _Tag('Already on order', AppColors.info),
                if (item.fromHub) const _Tag('From hub – use stock transfer', AppColors.warning),
                if (noUnit) const _Tag('No UOM group in Product Info', AppColors.warning),
                if (!item.hasRule && item.minBase == null)
                  const _Tag('No min-max level', AppColors.iconDefault),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  final String label;
  final double? value;
  final String uom;
  final Color? highlight;

  const _Figure({
    required this.label,
    required this.value,
    required this.uom,
    this.highlight,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppColors.iconDefault),
          ),
          const SizedBox(height: 2),
          Text(
            value == null ? '—' : '${formatQty(value)} $uom'.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: highlight ?? AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final Color color;
  const _Tag(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  final bool inCart;
  final String cartLabel;
  final bool enabled;
  final VoidCallback? onTap;

  const _AddButton({
    required this.inCart,
    required this.cartLabel,
    required this.enabled,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final active = enabled || inCart;
    final bg = inCart
        ? AppColors.success.withValues(alpha: 0.12)
        : (active ? AppColors.primary : AppColors.buttonDisabled);
    final fg = inCart
        ? AppColors.success
        : (active ? AppColors.iconOnPrimary : AppColors.buttonDisabledText);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onTap: active ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                inCart ? Icons.edit_rounded : Icons.add_shopping_cart_rounded,
                size: 16,
                color: fg,
              ),
              const SizedBox(width: 4),
              Text(
                inCart ? cartLabel : 'Add',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
