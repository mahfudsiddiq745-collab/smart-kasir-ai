import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:smart_kasir_ai/data/sembast_local_store.dart';
import 'package:smart_kasir_ai/domain/contracts.dart';
import 'package:smart_kasir_ai/domain/models.dart';
import 'package:smart_kasir_ai/domain/records.dart';
import 'package:smart_kasir_ai/domain/sync_service.dart';

class FakeGateway implements RemoteGateway {
  bool offline = false;
  PushResult result = PushResult.accepted;
  int pushes = 0;
  List<Product> server = [];

  @override
  bool get isEnabled => true;

  @override
  Future<PushResult> push(OutboxItem item) async {
    if (offline) throw NetworkException();
    pushes++;
    return result;
  }

  @override
  Future<List<String>> fetchCategories() async => [];

  @override
  Future<List<Contact>> fetchContacts() async => [];

  @override
  Future<List<Sale>> fetchSales(DateTime from, DateTime to) async => [];

  @override
  Future<List<Purchase>> fetchPurchases() async => [];

  @override
  Future<List<Expense>> fetchExpenses() async => [];

  @override
  Future<String?> fetchStoreName() async => null;

  @override
  Future<List<Product>> fetchProducts() async {
    if (offline) throw NetworkException();
    return server;
  }
}

const product = Product(
    id: 'p1', name: 'Pulpen', category: 'ATK', price: 3000, cost: 2000, stock: 10);

Sale sale({String id = 'sale-1', int qty = 2}) => Sale(
      id: id,
      createdAt: DateTime(2026, 1, 1),
      cashierId: 'k',
      items: [
        SaleItem(
            productId: 'p1', name: 'Pulpen', price: 3000, cost: 2000, qty: qty),
      ],
      paid: 100000,
    );

void main() {
  late SembastLocalStore store;
  late FakeGateway gateway;
  late SyncService sync;

  setUp(() async {
    final db = await newDatabaseFactoryMemory().openDatabase('test.db');
    store = SembastLocalStore(db);
    await store.seed([product]);
    gateway = FakeGateway();
    sync = SyncService(store, gateway);
  });

  test('penjualan yang sama tidak tersimpan dua kali', () async {
    await store.saveSale(sale());
    await store.saveSale(sale());
    expect((await store.sales()).length, 1);
    expect((await store.outbox()).length, 1);
    expect((await store.products()).single.stock, 8);
  });

  test('stok kurang membatalkan seluruh transaksi', () async {
    await expectLater(
        store.saveSale(sale(qty: 11)), throwsA(isA<StockException>()));
    expect(await store.sales(), isEmpty);
    expect(await store.outbox(), isEmpty);
  });

  test('offline: tetap menunggu, tidak dianggap tersinkron', () async {
    await store.saveSale(sale());
    gateway.offline = true;
    final report = await sync.syncNow();
    expect(report.online, isFalse);
    expect((await store.sales()).single.status, SyncStatus.pending);
    expect((await store.outbox()).length, 1);
  });

  for (final result in [PushResult.accepted, PushResult.duplicate]) {
    test('konfirmasi server ($result) menandai tersinkron', () async {
      await store.saveSale(sale());
      gateway.result = result;
      await sync.syncNow();
      expect((await store.sales()).single.status, SyncStatus.synced);
      expect(await store.outbox(), isEmpty);
    });
  }

  test('konflik disimpan dan tidak dikirim berulang', () async {
    await store.saveSale(sale());
    gateway.result = PushResult.conflict;
    await sync.syncNow();
    await sync.syncNow();
    expect((await store.sales()).single.status, SyncStatus.conflict);
    expect(gateway.pushes, 1);
  });

  test('stok server dikurangi penjualan yang belum terkirim', () async {
    await store.saveSale(sale());
    await store.mergeServerProducts([product.copyWith(stock: 20)]);
    expect((await store.products()).single.stock, 18);
  });

  test('barang dihapus hilang dari daftar dan tidak bisa dijual', () async {
    await store.saveProduct(product.copyWith(deleted: true));
    expect(await store.products(), isEmpty);
    await expectLater(store.saveSale(sale()), throwsA(isA<StockException>()));
  });

  test('tambah stok diantre dan tetap dihitung saat data server masuk',
      () async {
    await store.adjustStock('p1', 5);
    expect((await store.products()).single.stock, 15);
    expect((await store.outbox()).single.type, OutboxType.stock);
    await store.mergeServerProducts([product.copyWith(stock: 20)]);
    expect((await store.products()).single.stock, 25);
  });

  test('kategori yang belum terkirim tidak hilang', () async {
    await store.setCategory('Alat Tulis', deleted: false);
    await store.mergeServerCategories(['Minuman']);
    expect(await store.categories(),
        containsAll(<String>['Alat Tulis', 'Minuman']));
  });

  test('pembelian menambah stok sekali saja dan memperbarui modal', () async {
    final purchase = Purchase(
      id: 'beli-1',
      createdAt: DateTime(2026, 1, 1),
      items: const [
        PurchaseItem(productId: 'p1', name: 'Pulpen', qty: 5, cost: 2200),
      ],
    );
    await store.savePurchase(purchase);
    await store.savePurchase(purchase);
    final saved = (await store.products()).single;
    expect(saved.stock, 15);
    expect(saved.cost, 2200);
    await store.mergeServerProducts([product]);
    expect((await store.products()).single.stock, 15);
    await sync.syncNow();
    expect((await store.purchases()).single.status, SyncStatus.synced);
  });

  test('ringkasan penjualan dan nama pelanggan', () {
    final first = sale();
    final summary = SalesSummary([first, sale(id: 'sale-2', qty: 3)]);
    expect(summary.count, 2);
    expect(summary.revenue, 15000);
    expect(summary.profit, 5000);
    expect(summary.topItems.single.value.qty, 5);
    expect(first.toPayload().containsKey('customer_name'), isFalse);
    expect(
        Sale.fromMap({...first.toMap(), 'customer_name': 'Budi'}).customerName,
        'Budi');
  });

  test('pengeluaran mengurangi laba bersih dan bisa dihapus', () async {
    final expense = Expense(
        id: 'e1',
        spentAt: DateTime(2026, 1, 1),
        category: 'Gaji',
        amount: 500);
    await store.saveExpense(expense);
    final report = ProfitReport(
      sales: SalesSummary([sale()]),
      expenses: await store.expenses(),
      complete: true,
    );
    expect(report.sales.costOfGoods, 4000);
    expect(report.netProfit, 1500);
    await store.saveExpense(expense.copyWith(deleted: true));
    expect(await store.expenses(), isEmpty);
    expect((await store.outbox()).length, 2);
  });

  test('nama toko yang belum terkirim tidak tertimpa server', () async {
    await store.saveStoreName('Toko Baru');
    await store.mergeServerStoreName('Toko Lama');
    expect((await store.readMeta('store'))?['name'], 'Toko Baru');
    await sync.syncNow();
    await store.mergeServerStoreName('Toko Server');
    expect((await store.readMeta('store'))?['name'], 'Toko Server');
  });

  test('ubah barang menaikkan versi tanpa menimpa stok', () async {
    await store.saveProduct(product.copyWith(price: 3500, stock: 999));
    final saved = (await store.products()).single;
    expect(saved.version, 1);
    expect(saved.stock, 10);
    expect((await store.outbox()).single.payload['base_version'], 0);
  });
}
