import 'models.dart';

enum ContactKind { pelanggan, supplier }

class Contact {
  const Contact({
    required this.id,
    required this.kind,
    required this.name,
    this.phone = '',
    this.address = '',
    this.deleted = false,
  });

  final String id;
  final ContactKind kind;
  final String name;
  final String phone;
  final String address;
  final bool deleted;

  Map<String, Object?> toMap() => {
        'id': id,
        'kind': kind.name,
        'name': name,
        'phone': phone,
        'address': address,
        'deleted': deleted,
      };

  factory Contact.fromMap(Map<String, Object?> m) => Contact(
        id: m['id'] as String,
        kind: ContactKind.values.byName(m['kind'] as String),
        name: m['name'] as String,
        phone: (m['phone'] as String?) ?? '',
        address: (m['address'] as String?) ?? '',
        deleted: (m['deleted'] as bool?) ?? false,
      );
}

class PurchaseItem {
  const PurchaseItem({
    required this.productId,
    required this.name,
    required this.qty,
    required this.cost,
  });

  final String productId;
  final String name;
  final int qty;

  /// Harga beli per satuan.
  final int cost;

  int get subtotal => qty * cost;

  Map<String, Object?> toMap() =>
      {'product_id': productId, 'name': name, 'qty': qty, 'cost': cost};

  factory PurchaseItem.fromMap(Map<String, Object?> m) => PurchaseItem(
        productId: m['product_id'] as String,
        name: m['name'] as String,
        qty: (m['qty'] as num).toInt(),
        cost: (m['cost'] as num).toInt(),
      );
}

class Purchase {
  const Purchase({
    required this.id,
    required this.createdAt,
    required this.items,
    this.supplierName = '',
    this.status = SyncStatus.pending,
  });

  final String id;
  final DateTime createdAt;
  final List<PurchaseItem> items;
  final String supplierName;
  final SyncStatus status;

  int get total => items.fold(0, (sum, i) => sum + i.subtotal);

  Map<String, Object?> toPayload() => {
        'id': id,
        'created_at': createdAt.toUtc().toIso8601String(),
        'supplier_name': supplierName,
        'items': items.map((i) => i.toMap()).toList(),
        'total': total,
      };

  Map<String, Object?> toMap() => {...toPayload(), 'status': status.name};

  factory Purchase.fromMap(Map<String, Object?> m) => Purchase(
        id: m['id'] as String,
        createdAt: DateTime.parse(m['created_at'] as String),
        supplierName: (m['supplier_name'] as String?) ?? '',
        items: (m['items'] as List)
            .map((e) =>
                PurchaseItem.fromMap(Map<String, Object?>.from(e as Map)))
            .toList(),
        status: SyncStatus.values.byName((m['status'] as String?) ?? 'pending'),
      );
}

class SalesSummary {
  SalesSummary(Iterable<Sale> sales) {
    final byName = <String, ({int qty, int revenue})>{};
    for (final sale in sales) {
      count++;
      revenue += sale.total;
      profit += sale.profit;
      for (final item in sale.items) {
        final old = byName[item.name] ?? (qty: 0, revenue: 0);
        byName[item.name] = (
          qty: old.qty + item.qty,
          revenue: old.revenue + item.subtotal,
        );
      }
    }
    topItems = byName.entries.toList()
      ..sort((a, b) => b.value.qty.compareTo(a.value.qty));
  }

  int count = 0;
  int revenue = 0;
  int profit = 0;
  late final List<MapEntry<String, ({int qty, int revenue})>> topItems;
}
