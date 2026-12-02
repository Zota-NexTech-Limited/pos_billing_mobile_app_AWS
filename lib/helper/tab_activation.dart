import 'package:flutter/foundation.dart';

/// Which bottom-nav tab is open. Tabs stay alive (they keep scroll / data), so each list
/// screen listens to this and reloads itself every time the user switches to its tab.
class TabActivation {
  static const int billing = 0;
  static const int returnBill = 1;
  static const int party = 2;

  static final ValueNotifier<int> current = ValueNotifier<int>(billing);
}
