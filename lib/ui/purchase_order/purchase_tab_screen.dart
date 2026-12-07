import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/grn/grn_bloc/grn_bloc.dart';
import 'package:pos_billing/bloc/purchase_order/purchase_order_bloc/purchase_order_bloc.dart';
import 'package:pos_billing/helper/tab_activation.dart';
import 'package:pos_billing/ui/grn/grn_list_screen.dart';
import 'package:pos_billing/ui/purchase_order/purchase_order_screen.dart';

/// The Purchase tab: [ Purchase Orders | GRN ] switch at the top (see PurchaseSegmentToggle).
/// Both screens stay alive (they keep scroll / loaded data); the switch only swaps them.
class PurchaseTabScreen extends StatelessWidget {
  const PurchaseTabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (context) => PurchaseOrderBloc()),
        BlocProvider(create: (context) => GrnBloc()),
      ],
      child: ValueListenableBuilder<int>(
        valueListenable: TabActivation.purchaseSegment,
        builder: (context, segment, _) => IndexedStack(
          index: segment == TabActivation.grn ? 1 : 0,
          children: const [
            PurchaseOrderScreen(),
            GrnListScreen(),
          ],
        ),
      ),
    );
  }
}
