import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:pos_billing/helper/app_log.dart';
import 'package:pos_billing/helper/app_session.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Purchase Order cart – the draft.
///
/// Items are added from the tiles (one by one, or all below-min items at once) and stay here
/// until a vendor is picked and the order is placed. The server only accepts a PO that already
/// has a vendor, so the draft lives on the phone: saved per user + store, so closing the app
/// (or switching store) never loses or mixes up a cart.
class PoCartStore extends ChangeNotifier {
  PoCartStore._();
  static final PoCartStore instance = PoCartStore._();

  final List<PoCartItem> _items = [];
  String _loadedKey = '';

  List<PoCartItem> get items => List.unmodifiable(_items);
  int get count => _items.length;
  bool get isEmpty => _items.isEmpty;
  bool contains(String itemId) => _items.any((i) => i.itemId == itemId);
  PoCartItem? find(String itemId) {
    for (final i in _items) {
      if (i.itemId == itemId) return i;
    }
    return null;
  }

  double get subtotal => _items.fold(0, (s, i) => s + i.taxable);
  double get totalTax => _items.fold(0, (s, i) => s + i.tax);
  double get total => _items.fold(0, (s, i) => s + i.total);

  String get _key => 'po_cart_${AppSession.userId}_${AppSession.warehouseId}';

  /// Loads the signed-in user's cart for the active store (no-op when already loaded).
  Future<void> ensureLoaded() async {
    final key = _key;
    if (key == _loadedKey) return;
    _items.clear();
    _loadedKey = key;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw);
        if (list is List) {
          _items.addAll(
            list
                .whereType<Map>()
                .map((e) => PoCartItem.fromJson(Map<String, dynamic>.from(e)))
                .where((i) => i.itemId.isNotEmpty),
          );
        }
      }
    } catch (e) {
      AppLog.d('PoCartStore load failed: $e');
    }
    notifyListeners();
  }

  /// Adds [item], or – when it's already in the cart – leaves the existing line as it is.
  void add(PoCartItem item) {
    if (contains(item.itemId)) return;
    _items.add(item);
    _changed();
  }

  /// Adds every item not already in the cart; returns how many were added.
  int addAll(Iterable<PoCartItem> items) {
    var added = 0;
    for (final i in items) {
      if (contains(i.itemId)) continue;
      _items.add(i);
      added++;
    }
    if (added > 0) _changed();
    return added;
  }

  /// Adds [item], or replaces the cart line of the same item (quantity / unit / rate edited).
  void upsert(PoCartItem item) {
    final i = _items.indexWhere((e) => e.itemId == item.itemId);
    if (i < 0) {
      _items.add(item);
    } else {
      _items[i] = item;
    }
    _changed();
  }

  void remove(String itemId) {
    _items.removeWhere((i) => i.itemId == itemId);
    _changed();
  }

  /// Call after editing a line's quantity / unit / price in place.
  void updated() => _changed();

  void clear() {
    _items.clear();
    _changed();
  }

  /// Forget the in-memory cart (sign-out / store switch); the saved one stays on the phone.
  void reset() {
    _items.clear();
    _loadedKey = '';
    notifyListeners();
  }

  void _changed() {
    notifyListeners();
    _save();
  }

  Future<void> _save() async {
    if (_loadedKey.isEmpty) _loadedKey = _key;
    final key = _loadedKey;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_items.isEmpty) {
        await prefs.remove(key);
      } else {
        await prefs.setString(
          key,
          jsonEncode(_items.map((i) => i.toJson()).toList()),
        );
      }
    } catch (e) {
      AppLog.d('PoCartStore save failed: $e');
    }
  }
}
