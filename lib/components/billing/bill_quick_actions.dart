import 'package:flutter/material.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

class QuickAction {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// Shown, but greyed out (e.g. Other Stores – disabled on the web too).
  final bool disabled;

  const QuickAction({
    required this.icon,
    required this.label,
    this.onTap,
    this.disabled = false,
  });
}

/// The web billing toolbar, mobile style:
///   [⇄ Alternatives] [🏬 Other stores] [📦 Product] [📄 Past bills] [📍 Address]
class BillQuickActions extends StatelessWidget {
  final List<QuickAction> actions;

  const BillQuickActions({super.key, required this.actions});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          for (final a in actions) Expanded(child: _ActionButton(action: a)),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final QuickAction action;

  const _ActionButton({required this.action});

  @override
  Widget build(BuildContext context) {
    final disabled = action.disabled || action.onTap == null;
    final fg = disabled ? AppColors.iconDisabled : AppColors.textPrimary;
    return Tooltip(
      message: action.disabled ? '${action.label} – coming soon' : action.label,
      child: InkWell(
        onTap: disabled ? null : action.onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: disabled
                      ? AppColors.inputFill
                      : AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(color: AppColors.border),
                ),
                child: Icon(action.icon, size: 21, color: fg),
              ),
              const SizedBox(height: 5),
              Text(
                action.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: disabled
                      ? AppColors.iconDisabled
                      : AppColors.iconDefault,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
