enum UserRole { pemilik, kasir }

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.role,
  });

  final String id;
  final String name;
  final UserRole role;

  bool get isOwner => role == UserRole.pemilik;

  Map<String, Object?> toMap() => {'id': id, 'name': name, 'role': role.name};

  factory AppUser.fromMap(Map<String, Object?> m) => AppUser(
        id: m['id'] as String,
        name: (m['name'] as String?) ?? 'Pengguna',
        // Peran tidak dikenal diperlakukan sebagai kasir (hak paling kecil).
        role: m['role'] == 'pemilik' ? UserRole.pemilik : UserRole.kasir,
      );
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.cost,
    required this.stock,
    this.minStock = 5,
    this.tracksStock = true,
    this.version = 0,
    this.barcode = '',
    this.deleted = false,
  });

  final String id;
  final String name;
  final String category;
  final int price;
  final int cost;
  final int stock;
  final int minStock;

  /// false untuk jasa (contoh: fotokopi per lembar).
  final bool tracksStock;

  /// Dipakai untuk mendeteksi konflik antar perangkat.
  final int version;

  /// Kosong jika barang tidak punya barcode.
  final String barcode;

  /// Barang yang dihapus disembunyikan; riwayat penjualan tetap ada.
  final bool deleted;

  bool get isLowStock => tracksStock && stock <= minStock;

  Product copyWith({
    String? name,
    String? category,
    int? price,
    int? cost,
    int? stock,
    int? minStock,
    bool? tracksStock,
    int? version,
    String? barcode,
    bool? deleted,
  }) =>
      Product(
        id: id,
        name: name ?? this.name,
        category: category ?? this.category,
        price: price ?? this.price,
        cost: cost ?? this.cost,
        stock: stock ?? this.stock,
        minStock: minStock ?? this.minStock,
        tracksStock: tracksStock ?? this.tracksStock,
        version: version ?? this.version,
        barcode: barcode ?? this.barcode,
        deleted: deleted ?? this.deleted,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'category': category,
        'price': price,
        'cost': cost,
        'stock': stock,
        'min_stock': minStock,
        'tracks_stock': tracksStock,
        'version': version,
        'barcode': barcode,
        'deleted': deleted,
      };

  factory Product.fromMap(Map<String, Object?> m) => Product(
        id: m['id'] as String,
        name: m['name'] as String,
        category: m['category'] as String,
        price: (m['price'] as num).toInt(),
        cost: (m['cost'] as num).toInt(),
        stock: (m['stock'] as num).toInt(),
        minStock: (m['min_stock'] as num).toInt(),
        tracksStock: m['tracks_stock'] as bool,
        version: (m['version'] as num).toInt(),
        barcode: (m['barcode'] as String?) ?? '',
        deleted: (m['deleted'] as bool?) ?? false,
      );
}

class SaleItem {
  const SaleItem({
    required this.productId,
    required this.name,
    required this.price,
    required this.cost,
    required this.qty,
  });

  final String productId;
  final String name;
  final int price;
  final int cost;
  final int qty;

  int get subtotal => price * qty;
  int get profit => (price - cost) * qty;

  Map<String, Object?> toMap() => {
        'product_id': productId,
        'name': name,
        'price': price,
        'cost': cost,
        'qty': qty,
      };

  factory SaleItem.fromMap(Map<String, Object?> m) => SaleItem(
        productId: m['product_id'] as String,
        name: m['name'] as String,
        price: (m['price'] as num).toInt(),
        cost: (m['cost'] as num).toInt(),
        qty: (m['qty'] as num).toInt(),
      );
}

enum SyncStatus { pending, synced, failed, conflict }

String syncLabel(SyncStatus status) => switch (status) {
      SyncStatus.pending => 'Menunggu sinkron',
      SyncStatus.synced => 'Tersinkron',
      SyncStatus.failed => 'Ditolak server',
      SyncStatus.conflict => 'Konflik data',
    };

class Sale {
  const Sale({
    required this.id,
    required this.createdAt,
    required this.cashierId,
    required this.items,
    required this.paid,
    this.status = SyncStatus.pending,
    this.customerName = '',
  });

  /// Kosong untuk pembeli umum.
  final String customerName;

  /// UUID dibuat di perangkat, sehingga kirim ulang tidak menggandakan data.
  final String id;
  final DateTime createdAt;
  final String cashierId;
  final List<SaleItem> items;
  final int paid;
  final SyncStatus status;

  int get total => items.fold(0, (sum, i) => sum + i.subtotal);
  int get profit => items.fold(0, (sum, i) => sum + i.profit);
  int get change => paid - total;

  /// Isi yang dikirim ke server (tanpa status lokal).
  Map<String, Object?> toPayload() => {
        'id': id,
        'created_at': createdAt.toUtc().toIso8601String(),
        'cashier_id': cashierId,
        'items': items.map((i) => i.toMap()).toList(),
        'total': total,
        'paid': paid,
        // Hanya dikirim jika diisi, agar antrean lama tetap sama persis.
        if (customerName.isNotEmpty) 'customer_name': customerName,
      };

  Map<String, Object?> toMap() => {...toPayload(), 'status': status.name};

  factory Sale.fromMap(Map<String, Object?> m) => Sale(
        id: m['id'] as String,
        createdAt: DateTime.parse(m['created_at'] as String),
        cashierId: m['cashier_id'] as String,
        items: (m['items'] as List)
            .map((e) => SaleItem.fromMap(Map<String, Object?>.from(e as Map)))
            .toList(),
        paid: (m['paid'] as num).toInt(),
        customerName: (m['customer_name'] as String?) ?? '',
        status: SyncStatus.values.byName((m['status'] as String?) ?? 'pending'),
      );
}

enum OutboxType { sale, product, stock, category, purchase, contact, expense, setting }

/// Satu perubahan yang menunggu dikirim ke server.
class OutboxItem {
  const OutboxItem({
    required this.opId,
    required this.seq,
    required this.type,
    required this.entityId,
    required this.payload,
    this.status = SyncStatus.pending,
    this.error,
  });

  final String opId;
  final int seq;
  final OutboxType type;
  final String entityId;
  final Map<String, Object?> payload;
  final SyncStatus status;
  final String? error;

  OutboxItem withStatus(SyncStatus status, [String? error]) => OutboxItem(
        opId: opId,
        seq: seq,
        type: type,
        entityId: entityId,
        payload: payload,
        status: status,
        error: error,
      );

  Map<String, Object?> toMap() => {
        'op_id': opId,
        'seq': seq,
        'type': type.name,
        'entity_id': entityId,
        'payload': payload,
        'status': status.name,
        'error': error,
      };

  factory OutboxItem.fromMap(Map<String, Object?> m) => OutboxItem(
        opId: m['op_id'] as String,
        seq: (m['seq'] as num).toInt(),
        type: OutboxType.values.byName(m['type'] as String),
        entityId: m['entity_id'] as String,
        payload: Map<String, Object?>.from(m['payload'] as Map),
        status: SyncStatus.values.byName(m['status'] as String),
        error: m['error'] as String?,
      );
}
