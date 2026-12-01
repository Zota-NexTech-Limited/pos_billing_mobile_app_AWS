import 'package:flutter/material.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/helper/colors.dart';

class BillingScreen extends StatelessWidget {
  const BillingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: COLORS.background,
      body: Column(
        children: [
          AppHeaderBar(
            title: 'Billing',
            subtitle: 'Create new bills',
            leadingIcon: Icons.receipt_long_rounded,
          ),
          Expanded(
            child: AppStateView(
              icon: Icons.receipt_long_rounded,
              title: 'Billing',
              message: 'Billing screen is coming soon.',
            ),
          ),
        ],
      ),
    );
  }
}
