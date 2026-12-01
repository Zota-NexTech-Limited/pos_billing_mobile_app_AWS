import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/party/party_bloc/party_bloc.dart';
import 'package:pos_billing/components/bottom_nav/app_bottom_nav_bar.dart';
import 'package:pos_billing/components/bottom_nav/bottom_nav_item.dart';
import 'package:pos_billing/ui/billing/billing_screen.dart';
import 'package:pos_billing/ui/party/party_screen.dart';
import 'package:pos_billing/ui/return_bill/return_bill_screen.dart';

/// Root screen holding the 3 tabs and the animated bottom navigation.
class DashboardScreen extends StatefulWidget {
  final int initialIndex;

  const DashboardScreen({super.key, this.initialIndex = 0});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const List<BottomNavItemData> _tabs = [
    BottomNavItemData(label: 'Billing', icon: Icons.receipt_long_outlined, activeIcon: Icons.receipt_long_rounded),
    BottomNavItemData(
        label: 'Return Bill', icon: Icons.assignment_return_outlined, activeIcon: Icons.assignment_return_rounded),
    BottomNavItemData(label: 'Party', icon: Icons.groups_2_outlined, activeIcon: Icons.groups_2_rounded),
  ];

  final List<Widget> _pages = [
    const BillingScreen(),
    const ReturnBillScreen(),
    BlocProvider(
      create: (context) => PartyBloc(),
      child: const PartyScreen(),
    ),
  ];

  late int _currentIndex = widget.initialIndex;

  void _onTabTap(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: List.generate(_pages.length, (i) {
          final selected = i == _currentIndex;
          // Every tab stays alive (keeps scroll / loaded data); only the selected one is visible.
          return IgnorePointer(
            ignoring: !selected,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
              opacity: selected ? 1 : 0,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                offset: selected ? Offset.zero : Offset(i < _currentIndex ? -0.04 : 0.04, 0),
                child: TickerMode(enabled: selected, child: _pages[i]),
              ),
            ),
          );
        }),
      ),
      bottomNavigationBar: AppBottomNavBar(
        items: _tabs,
        currentIndex: _currentIndex,
        onTap: _onTabTap,
      ),
    );
  }
}
