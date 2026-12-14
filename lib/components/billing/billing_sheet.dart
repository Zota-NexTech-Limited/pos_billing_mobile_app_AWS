import 'package:flutter/material.dart';
import 'package:pos_billing/components/common/bottom_sheet_header.dart';
import 'package:pos_billing/helper/app_spacing.dart';
import 'package:pos_billing/helper/colors.dart';

/// Rounded white bottom sheet used by every Billing picker (item, customer, payment …).
///
///   BillingSheet.show(context, builder: (_) => BillingSheet(title: 'Add item', child: …));
class BillingSheet extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? footer;
  final String? actionLabel;
  final VoidCallback? onAction;

  const BillingSheet({
    super.key,
    required this.title,
    required this.child,
    this.footer,
    this.actionLabel,
    this.onAction,
  });

  /// [expand] = tall sheet (lists); false = sized to its content.
  /// [dismissible] = false: no tap-outside / drag-down close (the sheet closes itself).
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool expand = true,
    bool dismissible = true,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      isDismissible: dismissible,
      enableDrag: dismissible,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: AppColors.overlay,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: expand
            ? FractionallySizedBox(heightFactor: 0.92, child: builder(ctx))
            : builder(ctx),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              10,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: BottomSheetHeader(
              title: title,
              actionLabel: actionLabel,
              onAction: onAction,
            ),
          ),
          Flexible(child: child),
          if (footer != null)
            Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadow.withValues(alpha: 0.15),
                    blurRadius: 14,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(top: false, child: footer!),
            ),
        ],
      ),
    );
  }
}

/// Centered hint inside a sheet (empty search, no results).
class SheetHint extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const SheetHint({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    // Scrolls when the space left is shorter than the hint (small phones, keyboard open)
    // instead of throwing a "bottom overflowed by N pixels" error.
    return LayoutBuilder(
      builder: (context, constraints) {
        final content = Center(child: _content());
        if (!constraints.maxHeight.isFinite) return content;
        return SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: content,
          ),
        );
      },
    );
  }

  Widget _content() {
    return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 34, color: AppColors.primary),
            ),
            AppSpacing.gapMd,
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            AppSpacing.gapXxs,
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.iconDefault,
                height: 1.4,
              ),
            ),
          ],
        ),
      );
  }
}
