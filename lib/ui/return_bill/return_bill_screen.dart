import 'package:flutter/material.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/helper/colors.dart';

class ReturnBillScreen extends StatelessWidget {
  const ReturnBillScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: COLORS.background,
      body: Column(
        children: [
          AppHeaderBar(
            title: 'Return Bill',
            subtitle: 'Manage returned items',
            leadingIcon: Icons.assignment_return_rounded,
          ),
          Expanded(
            child: AppStateView(
              icon: Icons.assignment_return_rounded,
              title: 'Return Bill',
              message: 'Return bill screen is coming soon.',
            ),
          ),
        ],
      ),
    );
  }
}
