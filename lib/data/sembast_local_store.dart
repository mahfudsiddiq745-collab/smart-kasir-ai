import 'package:sembast/sembast.dart';
import 'package:uuid/uuid.dart';

import '../domain/contracts.dart';
import '../domain/models.dart';
import '../domain/records.dart';

class SembastLocalStore implements LocalStore {
  SembastLocalStore(this.db);

  final Database db;
  final _products = stringMapStoreFactory.store('products');
  final _sales = stringMapStoreFactory.store('sales');
  final _outbox = stringMapStoreFactory.store('outbox');
  final _contacts = stringMapStoreFactory.store('contacts');
  final _purchases = stringMapStoreFactory.store('purchases');
  final _expenses = stringMapStoreFactory.store('expenses');
  final _meta = stringMapStoreFactory.store('meta');

  @override
  Future<List<Product>> products() async {
    final rows = await _products.find(db);
    return rows
        .map((r) => Product.fromMap(r.value))
        .where((p) => !p.deleted)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  @override
  Future<List<Sale>> sales() async {
    final rows = await _sales.find(db);
    return rows.map((r) => Sale.fromMap(r.value)).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<int> _nextSeq(DatabaseClient txn) async {
    final current = await _meta.record('seq').get(txn);
    final next = ((current?['value'] as int?) ?? 0) + 1;
    await _meta.record('seq').put(txn, {'value': next});
    return next;
  }

  Future<void> _enqueue(DatabaseClient txn, String opId, OutboxType type,
      String entityId, Map<String, Object?> payload) async {
    final item = OutboxItem(
      opId: opId,
      seq: await _nextSeq(txn),
      type: type,
      entityId: entityId,
      payload: payload,
    );
    await _outbox.record(opId).put(txn, item.toMap());
  }

  @override
  Future<void> saveProduct(Product product) => db.transaction((txn) async {
        final old = await _products.record(product.id).get(txn);
        final previous = old == null ? null : Product.fromMap(old);
        final baseVersion = previous?.version ?? 0;
        // Stok produk lama hanya berubah lewat penjualan/pembelian.
        final saved = product.copyWith(
          version: baseVersion + 1,
          stock: previous?.stock ?? product.stock,
        );
        await _products.record(saved.id).put(txn, saved.toMap());
        final opId = const Uuid().v4();
        await _enqueue(txn, opId, OutboxType.product, saved.id, {
          ...saved.toMap(),
          'op_id': opId,
          'base_version': baseVersion,
        });
      });

  @override
  Future<void> saveSale(Sale sale) => db.transaction((txn) async {
        if (await _sales.record(sale.id).exists(txn)) return;
        if (sale.items.isEmpty) throw StockException('Keranjang kosong.');
        if (sale.paid < sale.total) {
          throw StockException('Uang diterima kurang.');
        }
        for (final item in sale.items) {
          final row = await _products.record(item.productId).get(txn);
          if (row == null) {
            throw StockException('${item.name} tidak ditemukan.');
          }
          final product = Product.fromMap(row);
          if (product.deleted) {
            throw StockException('${product.name} sudah dihapus.');
          }
          if (!product.tracksStock) continue;
          if (product.stock < item.qty) {
            // Melempar error membatalkan seluruh transaksi.
            throw StockException('Stok ${product.name} tidak cukup.');
          }
          await _products.record(product.id).put(
              txn, product.copyWith(stock: product.stock - item.qty).toMap());
        }
        await _sales.record(sale.id).put(txn, sale.toMap());
        await _enqueue(
            txn, sale.id, OutboxType.sale, sale.id, sale.toPayload());
      });

  Future<List<OutboxItem>> _readOutbox(DatabaseClient client) async {
    final rows = await _outbox.find(client);
    return rows.map((r) => OutboxItem.fromMap(r.value)).toList()
      ..sort((a, b) => a.seq.compareTo(b.seq));
  }

  @override
  Future<List<OutboxItem>> outbox() => _readOutbox(db);

  Future<void> _setSaleStatus(
      DatabaseClient txn, String id, SyncStatus status) async {
    final row = await _sales.record(id).get(txn);
    if (row == null) return;
    await _sales.record(id).put(txn, {...row, 'status': status.name});
  }

  @override
  Future<void> updateOutbox(OutboxItem item) => db.transaction((txn) async {
        await _outbox.record(item.opId).put(txn, item.toMap());
        if (item.type == OutboxType.sale) {
          await _setSaleStatus(txn, item.entityId, item.status);
        } else if (item.type == OutboxType.purchase) {
          await _setPurchaseStatus(txn, item.entityId, item.status);
        }
      });

  @override
  Future<void> confirm(OutboxItem item) => db.transaction((txn) async {
        await _outbox.record(item.opId).delete(txn);
        if (item.type == OutboxType.sale) {
          await _setSaleStatus(txn, item.entityId, SyncStatus.synced);
        } else if (item.type == OutboxType.purchase) {
          await _setPurchaseStatus(txn, item.entityId, SyncStatus.synced);
        }
      });

  @override
  Future<void> discardProductChanges(String productId) =>
      db.transaction((txn) async {
        var neverOnServer = false;
        for (final item in await _readOutbox(txn)) {
          if ((item.type != OutboxType.product &&
                  item.type != OutboxType.stock) ||
              item.entityId != productId) {
            continue;
          }
          if (item.type == OutboxType.product &&
              item.payload['base_version'] == 0) {
            neverOnServer = true;
          }
          await _outbox.record(item.opId).delete(txn);
        }
        if (neverOnServer) await _products.record(productId).delete(txn);
      });

  @override
  Future<void> mergeServerProducts(List<Product> products) =>
      db.transaction((txn) async {
        final editing = <String>{};
        final unsent = <String, int>{};
        for (final item in await _readOutbox(txn)) {
          if (item.type == OutboxType.product) {
            editing.add(item.entityId);
            continue;
          }
          if (item.type == OutboxType.stock) {
            unsent[item.entityId] = (unsent[item.entityId] ?? 0) +
                (item.payload['delta'] as num).toInt();
            continue;
          }
          if (item.type == OutboxType.purchase) {
            for (final raw in item.payload['items'] as List) {
              final bought =
                  PurchaseItem.fromMap(Map<String, Object?>.from(raw as Map));
              unsent[bought.productId] =
                  (unsent[bought.productId] ?? 0) + bought.qty;
            }
            continue;
          }
          if (item.type != OutboxType.sale) continue;
          for (final raw in item.payload['items'] as List) {
            final sold = SaleItem.fromMap(Map<String, Object?>.from(raw as Map));
            unsent[sold.productId] = (unsent[sold.productId] ?? 0) - sold.qty;
          }
        }
        for (final product in products) {
          if (editing.contains(product.id)) continue;
          final stock = product.tracksStock
              ? product.stock + (unsent[product.id] ?? 0)
              : product.stock;
          await _products
              .record(product.id)
              .put(txn, product.copyWith(stock: stock).toMap());
        }
      });

  @override
  Future<void> adjustStock(String productId, int delta) =>
      db.transaction((txn) async {
        final row = await _products.record(productId).get(txn);
        if (row == null) throw StockException('Barang tidak ditemukan.');
        final product = Product.fromMap(row);
        if (delta == 0 || !product.tracksStock || product.deleted) return;
        await _products.record(productId).put(
            txn, product.copyWith(stock: product.stock + delta).toMap());
        final opId = const Uuid().v4();
        await _enqueue(txn, opId, OutboxType.stock, productId, {
          'op_id': opId,
          'product_id': productId,
          'name': product.name,
          'delta': delta,
        });
      });

  Future<Set<String>> _readCategories(DatabaseClient client) async {
    final row = await _meta.record('categories').get(client);
    return {...((row?['names'] as List?) ?? const []).cast<String>()};
  }

  Future<void> _writeCategories(DatabaseClient client, Set<String> names) async {
    await _meta.record('categories').put(client, {'names': names.toList()});
  }

  @override
  Future<List<String>> categories() async =>
      (await _readCategories(db)).toList();

  @override
  Future<void> setCategory(String name, {required bool deleted}) =>
      db.transaction((txn) async {
        final names = await _readCategories(txn);
        deleted ? names.remove(name) : names.add(name);
        await _writeCategories(txn, names);
        final opId = const Uuid().v4();
        await _enqueue(txn, opId, OutboxType.category, name,
            {'op_id': opId, 'name': name, 'deleted': deleted});
      });

  @override
  Future<void> mergeServerCategories(List<String> server) =>
      db.transaction((txn) async {
        final names = {...server};
        for (final item in await _readOutbox(txn)) {
          if (item.type != OutboxType.category) continue;
          item.payload['deleted'] == true
              ? names.remove(item.entityId)
              : names.add(item.entityId);
        }
        await _writeCategories(txn, names);
      });

  Future<void> _setPurchaseStatus(
      DatabaseClient txn, String id, SyncStatus status) async {
    final row = await _purchases.record(id).get(txn);
    if (row == null) return;
    await _purchases.record(id).put(txn, {...row, 'status': status.name});
  }

  @override
  Future<List<Contact>> contacts() async {
    final rows = await _contacts.find(db);
    return rows
        .map((r) => Contact.fromMap(r.value))
        .where((c) => !c.deleted)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  @override
  Future<void> saveContact(Contact contact) => db.transaction((txn) async {
        await _contacts.record(contact.id).put(txn, contact.toMap());
        await _enqueue(txn, const Uuid().v4(), OutboxType.contact, contact.id,
            contact.toMap());
      });

  @override
  Future<void> mergeServerContacts(List<Contact> server) =>
      db.transaction((txn) async {
        final editing = {
          for (final item in await _readOutbox(txn))
            if (item.type == OutboxType.contact) item.entityId,
        };
        for (final contact in server) {
          if (editing.contains(contact.id)) continue;
          await _contacts.record(contact.id).put(txn, contact.toMap());
        }
      });

  @override
  Future<void> saveStoreName(String name) => db.transaction((txn) async {
        await _meta.record('store').put(txn, {'name': name});
        await _enqueue(txn, const Uuid().v4(), OutboxType.setting, 'store',
            {'name': name});
      });

  @override
  Future<void> mergeServerStoreName(String? name) =>
      db.transaction((txn) async {
        if (name == null) return;
        final pending = (await _readOutbox(txn))
            .any((i) => i.type == OutboxType.setting);
        if (!pending) await _meta.record('store').put(txn, {'name': name});
      });

  @override
  Future<List<Expense>> expenses() async {
    final rows = await _expenses.find(db);
    return rows
        .map((r) => Expense.fromMap(r.value))
        .where((e) => !e.deleted)
        .toList()
      ..sort((a, b) => b.spentAt.compareTo(a.spentAt));
  }

  @override
  Future<void> saveExpense(Expense expense) => db.transaction((txn) async {
        await _expenses.record(expense.id).put(txn, expense.toMap());
        await _enqueue(txn, const Uuid().v4(), OutboxType.expense, expense.id,
            expense.toMap());
      });

  @override
  Future<void> mergeServerExpenses(List<Expense> server) =>
      db.transaction((txn) async {
        final editing = {
          for (final item in await _readOutbox(txn))
            if (item.type == OutboxType.expense) item.entityId,
        };
        for (final expense in server) {
          if (editing.contains(expense.id)) continue;
          await _expenses.record(expense.id).put(txn, expense.toMap());
        }
      });

  @override
  Future<List<Purchase>> purchases() async {
    final rows = await _purchases.find(db);
    return rows.map((r) => Purchase.fromMap(r.value)).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<void> savePurchase(Purchase purchase) => db.transaction((txn) async {
        if (await _purchases.record(purchase.id).exists(txn)) return;
        if (purchase.items.isEmpty) throw StockException('Pembelian kosong.');
        for (final item in purchase.items) {
          final row = await _products.record(item.productId).get(txn);
          final product = row == null ? null : Product.fromMap(row);
          if (product == null || product.deleted || item.qty <= 0) {
            throw StockException('${item.name} tidak dapat dibeli.');
          }
          await _products.record(product.id).put(
              txn,
              product
                  .copyWith(stock: product.stock + item.qty, cost: item.cost)
                  .toMap());
        }
        await _purchases.record(purchase.id).put(txn, purchase.toMap());
        await _enqueue(txn, purchase.id, OutboxType.purchase, purchase.id,
            purchase.toPayload());
      });

  @override
  Future<void> seed(List<Product> products) => db.transaction((txn) async {
        if (await _products.count(txn) > 0) return;
        for (final p in products) {
          await _products.record(p.id).put(txn, p.toMap());
        }
      });

  @override
  Future<Map<String, Object?>?> readMeta(String key) =>
      _meta.record(key).get(db);

  @override
  Future<void> writeMeta(String key, Map<String, Object?> value) async {
    await _meta.record(key).put(db, value);
  }
}
