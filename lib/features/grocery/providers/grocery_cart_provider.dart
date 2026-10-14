import 'package:flutter/foundation.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';

/// App-wide grocery cart. Keyed by product id — fine while there is a single
/// store; if multi-store arrives, scope the key to storeId+productId.
class GroceryCartProvider extends ChangeNotifier {
  final Map<int, CartItem> _items = {};

  List<CartItem> get items => _items.values.toList();

  int get count => _items.length;

  int get totalQty => _items.values.fold(0, (sum, it) => sum + it.qty);

  double get subtotal => _items.values.fold(0, (sum, it) => sum + it.lineTotal);

  /// Sum of the printed (MRP) prices across the cart — the "actual" total the
  /// customer sees before the OneDistrict discount is applied.
  double get mrpTotal => _items.values.fold(0, (sum, it) => sum + it.mrpLineTotal);

  /// The saving the customer makes versus the printed price, surfaced as the
  /// "OneDistrict Discount". Never negative.
  double get oneDistrictDiscount {
    final d = mrpTotal - subtotal;
    return d < 0 ? 0 : d;
  }

  bool get isEmpty => _items.isEmpty;

  int qtyOf(GroceryProduct p) => _items[p.id]?.qty ?? 0;

  void add(GroceryProduct product, {int qty = 1}) {
    if (qty <= 0) return;
    final existing = _items[product.id];
    if (existing != null) {
      existing.qty += qty;
    } else {
      _items[product.id] = CartItem(product: product, qty: qty);
    }
    notifyListeners();
  }

  void setQty(GroceryProduct product, int qty) {
    if (qty <= 0) {
      _items.remove(product.id);
    } else {
      final existing = _items[product.id];
      if (existing != null) {
        existing.qty = qty;
      } else {
        _items[product.id] = CartItem(product: product, qty: qty);
      }
    }
    notifyListeners();
  }

  void decrement(GroceryProduct product) {
    final existing = _items[product.id];
    if (existing == null) return;
    if (existing.qty <= 1) {
      _items.remove(product.id);
    } else {
      existing.qty--;
    }
    notifyListeners();
  }

  void remove(GroceryProduct product) {
    _items.remove(product.id);
    notifyListeners();
  }

  /// Replaces the cart contents (used when editing an existing order).
  void replaceAll(List<CartItem> items) {
    _items
      ..clear()
      ..addEntries(items.map((it) => MapEntry(it.product.id, it)));
    notifyListeners();
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }
}