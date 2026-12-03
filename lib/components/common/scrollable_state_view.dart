import 'package:flutter/material.dart';
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/helper/colors.dart';

/// [AppStateView] that still scrolls, so pull-to-refresh works on empty / error states.
class ScrollableStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color iconColor;

  const ScrollableStateView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.iconColor = AppColors.iconPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: constraints.maxHeight * 0.85,
            child: AppStateView(
              icon: icon,
              title: title,
              message: message,
              actionLabel: actionLabel,
              onAction: onAction,
              iconColor: iconColor,
            ),
          ),
        ],
      ),
    );
  }
}
