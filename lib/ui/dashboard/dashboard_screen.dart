import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/helper/tab_activation.dart';
import 'package:pos_billing/bloc/billing/billing_bloc/billing_bloc.dart';
import 'package:pos_billing/bloc/party/party_bloc/party_bloc.dart';
import 'package:pos_billing/bloc/return_bill/return_bill_bloc/return_bill_bloc.dart';
import 'package:pos_billing/components/animation_components/sliding_tab_view.dart';
import 'package:pos_billing/components/bottom_nav/app_bottom_nav_bar.dart';
import 'package:pos_billing/components/bottom_nav/bottom_nav_item.dart';
import 'package:pos_billing/ui/billing/billing_screen.dart';
import 'package:pos_billing/ui/party/party_screen.dart';
import 'package:pos_billing/ui/purchase_order/purchase_tab_screen.dart';
import 'package:pos_billing/ui/return_bill/return_bill_screen.dart';

/// Root screen holding the 4 tabs and the animated bottom navigation.
class DashboardScreen extends StatefulWidget {
  final int initialIndex;

  const DashboardScreen({super.key, this.initialIndex = 0});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const List<BottomNavItemData> _tabs = [
    BottomNavItemData(
      label: 'Billing',
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
    ),
    BottomNavItemData(
      label: 'Return Bill',
      icon: Icons.assignment_return_outlined,
      activeIcon: Icons.assignment_return_rounded,
    ),
    BottomNavItemData(
      label: 'Party',
      icon: Icons.groups_2_outlined,
      activeIcon: Icons.groups_2_rounded,
    ),
    BottomNavItemData(
      label: 'Purchase',
      icon: Icons.local_shipping_outlined,
      activeIcon: Icons.local_shipping_rounded,
    ),
  ];

  final List<Widget> _pages = [
    BlocProvider(
      create: (context) => BillingBloc(),
      child: const BillingScreen(),
    ),
    BlocProvider(
      create: (context) => ReturnBillBloc(),
      child: const ReturnBillScreen(),
    ),
    BlocProvider(create: (context) => PartyBloc(), child: const PartyScreen()),
    // Purchase Orders | GRN (provides both blocs)
    const PurchaseTabScreen(),
  ];

  late int _currentIndex = widget.initialIndex;
  late int _previousIndex = widget.initialIndex;

  void _onTabTap(int index) {
    if (index == _currentIndex) return;
    setState(() {
      _previousIndex = _currentIndex;
      _currentIndex = index;
    });
    // the opened tab reloads its list (see TabActivation)
    TabActivation.current.value = index;
  }

  @override
  void initState() {
    super.initState();
    TabActivation.current.value = _currentIndex;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      // every tab stays alive (keeps scroll / loaded data) and slides left / right
      body: SlidingTabView(
        currentIndex: _currentIndex,
        previousIndex: _previousIndex,
        children: _pages,
      ),
      bottomNavigationBar: AppBottomNavBar(
        items: _tabs,
        currentIndex: _currentIndex,
        onTap: _onTabTap,
      ),
    );
  }
}
