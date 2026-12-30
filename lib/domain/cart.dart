import 'models.dart';

/// Barang dengan barcode yang sama persis, atau null.
Product? findByBarcode(Iterable<Product> products, String code) {
  final wanted = code.trim();
  if (wanted.isEmpty) return null;
  for (final product in products) {
    if (product.barcode == wanted) return product;
  }
  return null;
}

/// Kode internal untuk barang tanpa barcode pabrik (13 digit, awalan 20).
String makeBarcode(Iterable<Product> products, DateTime now) {
  var number = now.millisecondsSinceEpoch % 100000000000;
  String code() => '20${number.toString().padLeft(11, '0')}';
  while (findByBarcode(products, code()) != null) {
    number++;
  }
  return code();
}

class CartLine {
  CartLine(this.product, this.qty);

  final Product product;
  int qty;

  int get subtotal => product.price * qty;
}

class Cart {
  final Map<String, CartLine> _lines = {};

  List<CartLine> get lines => _lines.values.toList();
  bool get isEmpty => _lines.isEmpty;
  int get count => _lines.values.fold(0, (s, l) => s + l.qty);
  int get total => _lines.values.fold(0, (s, l) => s + l.subtotal);

  /// Mengembalikan false jika stok tidak cukup.
  bool add(Product product) =>
      setQty(product, (_lines[product.id]?.qty ?? 0) + 1);

  bool setQty(Product product, int qty) {
    if (qty <= 0) {
      _lines.remove(product.id);
      return true;
    }
    if (product.tracksStock && qty > product.stock) return false;
    _lines[product.id] = CartLine(product, qty);
    return true;
  }

  void clear() => _lines.clear();

  List<SaleItem> toItems() => [
        for (final l in _lines.values)
          SaleItem(
            productId: l.product.id,
            name: l.product.name,
            price: l.product.price,
            cost: l.product.cost,
            qty: l.qty,
          ),
      ];
}
