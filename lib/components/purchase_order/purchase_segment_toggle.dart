import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/tab_activation.dart';

/// [ Purchase Orders | GRN ] – the switch at the top of the Purchase tab (sits on the orange
/// header). The selected segment lives in [TabActivation.purchaseSegment], so both screens of
/// the tab show the same switch and stay in step.
class PurchaseSegmentToggle extends StatelessWidget {
  const PurchaseSegmentToggle({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: TabActivation.purchaseSegment,
      builder: (context, selected, _) => Container(
        height: 40,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: AppColors.textOnPrimary.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.textOnPrimary.withValues(alpha: 0.22)),
        ),
        child: Row(
          children: [
            _Segment(
              label: 'Purchase Orders',
              icon: Icons.local_shipping_outlined,
              selected: selected == TabActivation.purchaseOrders,
              onTap: () => TabActivation.purchaseSegment.value = TabActivation.purchaseOrders,
            ),
            _Segment(
              label: 'GRN',
              icon: Icons.move_to_inbox_outlined,
              selected: selected == TabActivation.grn,
              onTap: () => TabActivation.purchaseSegment.value = TabActivation.grn,
            ),
          ],
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _Segment({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textOnPrimary;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: selected ? null : onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.cardBackground : Colors.transparent,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm + 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
