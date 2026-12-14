import 'package:flutter/widgets.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/grn_repository.dart';
import 'package:pos_billing/repository/purchase_order_repository.dart';

/// Every screen shows the latest data from the API: whenever a new screen opens, all
/// API data kept in memory (locations, units, customers, items, batches, vendors …) is
/// dropped, so the screen fetches it again. Within one open screen a value is still
/// reused, so a bill with many lines doesn't call the same API once per line.
///
/// Registered in MaterialApp.navigatorObservers (main.dart). Bottom sheets and dialogs
/// don't count as a new screen, so opening the payment sheet keeps the bill's data.
class FreshDataObserver extends NavigatorObserver {
  static void clearApiCaches() {
    BillingRepository.instance.clearCaches();
    PurchaseOrderRepository.instance.clearCaches();
    GrnRepository.instance.clearCaches();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) clearApiCaches();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute is PageRoute) clearApiCaches();
  }
}
