import 'package:flutter/foundation.dart';
import 'package:wasalli_core/wasalli_core.dart';

class CartLine {
  CartLine({
    required this.id,
    required this.productId,
    required this.name,
    required this.unitPrice,
    required this.quantity,
    this.optionValueIds = const [],
    this.optionsLabel = '',
  });
  final String id;
  final int productId;
  final String name;
  final double unitPrice;
  final int quantity;
  final List<int> optionValueIds;
  final String optionsLabel;
  double get lineTotal => unitPrice * quantity;
  CartLine withQuantity(int q) => CartLine(
        id: id,
        productId: productId,
        name: name,
        unitPrice: unitPrice,
        quantity: q,
        optionValueIds: optionValueIds,
        optionsLabel: optionsLabel,
      );
}

/// Panier de l'utilisateur : un seul restaurant à la fois.
class CartModel extends ChangeNotifier {
  int? restaurantId;
  String? restaurantName;
  final List<CartLine> _lines = [];

  List<CartLine> get lines => List.unmodifiable(_lines);
  bool get isEmpty => _lines.isEmpty;
  int get count => _lines.fold(0, (n, l) => n + l.quantity);
  double get subtotal => _lines.fold(0.0, (s, l) => s + l.lineTotal);

  /// Identifiant stable d'une ligne : même produit + mêmes options => même ligne.
  static String lineId(int productId, List<int> optionIds) {
    final sorted = [...optionIds]..sort();
    return '$productId:${sorted.join(',')}';
  }

  bool conflictsWith(int otherRestaurantId) => restaurantId != null && restaurantId != otherRestaurantId && !isEmpty;

  void add(int restaurant, String restaurantLabel, CartLine line) {
    restaurantId = restaurant;
    restaurantName = restaurantLabel;
    final i = _lines.indexWhere((l) => l.id == line.id);
    if (i >= 0) {
      _lines[i] = _lines[i].withQuantity((_lines[i].quantity + line.quantity).clamp(1, 99));
    } else {
      _lines.add(line);
    }
    notifyListeners();
  }

  void setQuantity(String id, int quantity) {
    final i = _lines.indexWhere((l) => l.id == id);
    if (i < 0) return;
    if (quantity <= 0) {
      _lines.removeAt(i);
      if (_lines.isEmpty) {
        restaurantId = null;
        restaurantName = null;
      }
    } else {
      _lines[i] = _lines[i].withQuantity(quantity.clamp(1, 99));
    }
    notifyListeners();
  }

  void clear() {
    if (_lines.isEmpty && restaurantId == null) return;
    _lines.clear();
    restaurantId = null;
    restaurantName = null;
    notifyListeners();
  }

  List<OrderItemRequest> toOrderItems() => [
        for (final l in _lines) OrderItemRequest(productId: l.productId, quantity: l.quantity, optionValueIds: l.optionValueIds),
      ];
}
