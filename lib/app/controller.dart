import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/env.dart';
import '../domain/cart.dart';
import '../domain/contracts.dart';
import '../domain/export.dart';
import '../domain/models.dart';
import '../domain/printing.dart';
import '../domain/records.dart';
import '../domain/sync_service.dart';
import '../domain/xlsx.dart';
import '../platform/save_file_io.dart'
    if (dart.library.js_interop) '../platform/save_file_web.dart';

/// Penghubung antara tampilan dan logika bisnis.
class AppController extends ChangeNotifier {
  AppController({
    required this.store,
    required this.auth,
    required RemoteGateway gateway,
    required this.ai,
    required this.printer,
    this.userAdmin,
  })  : isCloud = gateway.isEnabled,
        _sync = SyncService(store, gateway);

  final LocalStore store;
  final AuthService auth;
  final AiService ai;
  final PrinterService printer;
  final UserAdmin? userAdmin;
  final bool isCloud;
  final SyncService _sync;
  Timer? _timer;

  AppUser? user;
  List<Product> products = [];
  List<String> categories = [];
  List<Contact> contacts = [];
  List<Expense> expenses = [];
  String storeName = Env.storeName;

  // Pengaturan printer disimpan per perangkat.
  PaperSize paperSize = PaperSize.mm58;
  String printerName = '';
  String printerAddress = '';
  static const otherCategory = 'Lainnya';
  List<Sale> sales = [];
  List<OutboxItem> outbox = [];
  final cart = Cart();
  bool online = true;
  bool syncing = false;

  Future<void> start() async {
    user = await auth.restore();
    await reload();
    if (isCloud) {
      _timer = Timer.periodic(const Duration(seconds: 30), (_) => sync());
      unawaited(sync());
    }
  }

  Future<void> reload() async {
    products = await store.products();
    sales = await store.sales();
    outbox = await store.outbox();
    contacts = await store.contacts();
    expenses = await store.expenses();
    storeName =
        (await store.readMeta('store'))?['name'] as String? ?? Env.storeName;
    final saved = await store.readMeta('printer');
    paperSize = saved?['size'] == 'mm80' ? PaperSize.mm80 : PaperSize.mm58;
    printerName = saved?['name'] as String? ?? '';
    printerAddress = saved?['address'] as String? ?? '';
    categories = {
      ...await store.categories(),
      for (final p in products) p.category,
    }.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    notifyListeners();
  }

  Future<void> signIn(String email, String password) async {
    user = await auth.signIn(email, password);
    notifyListeners();
    unawaited(sync());
  }

  Future<void> signOut() async {
    await auth.signOut();
    user = null;
    cart.clear();
    notifyListeners();
  }

  Future<void> sync() async {
    if (!isCloud || user == null || syncing) return;
    syncing = true;
    notifyListeners();
    try {
      online = (await _sync.syncNow()).online;
    } catch (e) {
      debugPrint('Sinkronisasi gagal: $e');
      online = false;
    } finally {
      syncing = false;
      await reload();
    }
  }

  void changeCart(void Function(Cart cart) change) {
    change(cart);
    notifyListeners();
  }

  List<Contact> contactsOf(ContactKind kind) =>
      contacts.where((c) => c.kind == kind).toList();

  Future<void> saveContact(Contact contact) async {
    await store.saveContact(contact);
    await reload();
    unawaited(sync());
  }

  Future<void> saveStoreName(String name) async {
    await store.saveStoreName(name);
    await reload();
    unawaited(sync());
  }

  Future<void> savePrinter({PaperSize? size, PrinterDevice? device}) async {
    await store.writeMeta('printer', {
      'size': (size ?? paperSize).name,
      'name': device?.name ?? printerName,
      'address': device?.address ?? printerAddress,
    });
    await reload();
  }

  Future<void> printReceipt(Sale sale, PaperSize size) => printer.printLines(
        buildReceipt(sale, storeName, size),
        size,
        bluetoothAddress: printerAddress,
      );

  Future<void> testPrint() => printer.printLines(
        [storeName, '-' * paperSize.columns, 'Tes cetak berhasil.'],
        paperSize,
        bluetoothAddress: printerAddress,
      );

  /// Mengembalikan false jika data server tidak bisa diambil.
  Future<bool> exportExcel() async {
    final now = DateTime.now();
    final report = await salesReport(
        DateTime(2000), DateTime(now.year, now.month, now.day + 1));
    var complete = report.complete;
    if (isCloud) {
      try {
        await store.mergeServerExpenses(await _sync.remote.fetchExpenses());
        await reload();
      } on NetworkException {
        complete = false;
      }
    }
    final bytes = buildXlsx(buildExportSheets(
      products: products,
      sales: report.sales,
      purchases: await purchaseHistory(),
      expenses: expenses,
      contacts: contacts,
    ));
    String two(int n) => n.toString().padLeft(2, '0');
    await saveFile(
      bytes,
      'santosa-mandiri-${now.year}-${two(now.month)}-${two(now.day)}.xlsx',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    return complete || !isCloud;
  }

  Future<void> saveExpense(Expense expense) async {
    await store.saveExpense(expense);
    await reload();
    unawaited(sync());
  }

  Future<ProfitReport> profitReport(DateTime from, DateTime to) async {
    var complete = true;
    if (isCloud) {
      try {
        await store.mergeServerExpenses(await _sync.remote.fetchExpenses());
        await reload();
      } on NetworkException {
        complete = false;
      }
    }
    final report = await salesReport(from, to);
    return ProfitReport(
      sales: SalesSummary(report.sales),
      expenses: expenses
          .where((e) => !e.spentAt.isBefore(from) && e.spentAt.isBefore(to))
          .toList(),
      complete: complete && report.complete,
    );
  }

  Future<void> savePurchase(
      String supplierName, List<PurchaseItem> items) async {
    await store.savePurchase(Purchase(
      id: const Uuid().v4(),
      createdAt: DateTime.now(),
      supplierName: supplierName,
      items: List.of(items),
    ));
    await reload();
    unawaited(sync());
  }

  /// Riwayat dari server digabung dengan yang belum terkirim.
  Future<List<Purchase>> purchaseHistory() async {
    final byId = <String, Purchase>{};
    if (isCloud) {
      try {
        for (final p in await _sync.remote.fetchPurchases()) {
          byId[p.id] = p;
        }
      } on NetworkException {
        // Offline: tampilkan data perangkat ini saja.
      }
    }
    for (final p in await store.purchases()) {
      byId.putIfAbsent(p.id, () => p);
    }
    return byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// [complete] false berarti hanya data perangkat ini.
  Future<({List<Sale> sales, bool complete})> salesReport(
      DateTime from, DateTime to) async {
    final byId = <String, Sale>{};
    var complete = false;
    if (isCloud) {
      try {
        for (final s in await _sync.remote.fetchSales(from, to)) {
          byId[s.id] = s;
        }
        complete = true;
      } on NetworkException {
        complete = false;
      }
    }
    for (final s in await store.sales()) {
      if (!s.createdAt.isBefore(from) && s.createdAt.isBefore(to)) {
        byId.putIfAbsent(s.id, () => s);
      }
    }
    final list = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return (sales: list, complete: complete);
  }

  Future<Sale> checkout(int paid, {String customerName = ''}) async {
    final sale = Sale(
      id: const Uuid().v4(),
      createdAt: DateTime.now(),
      cashierId: user!.id,
      items: cart.toItems(),
      paid: paid,
      customerName: customerName,
    );
    await store.saveSale(sale);
    cart.clear();
    await reload();
    unawaited(sync());
    return sale;
  }

  Future<void> saveProduct(Product product) async {
    await store.saveProduct(product);
    if (product.deleted) cart.setQty(product, 0);
    await reload();
    unawaited(sync());
  }

  Future<void> adjustStock(String productId, int delta) async {
    await store.adjustStock(productId, delta);
    await reload();
    unawaited(sync());
  }

  Future<void> addCategory(String name) async {
    await store.setCategory(name, deleted: false);
    await reload();
    unawaited(sync());
  }

  Future<void> renameCategory(String from, String to) async {
    if (from == to) return;
    await store.setCategory(to, deleted: false);
    await _removeAndMove(from, to);
  }

  Future<void> removeCategory(String name) =>
      _removeAndMove(name, otherCategory);

  Future<void> _removeAndMove(String from, String to) async {
    for (final product in products.where((p) => p.category == from).toList()) {
      await store.saveProduct(product.copyWith(category: to));
    }
    await store.setCategory(from, deleted: true);
    await reload();
    unawaited(sync());
  }

  Future<void> retry(OutboxItem item) async {
    await store.updateOutbox(item.withStatus(SyncStatus.pending));
    await reload();
    await sync();
  }

  Future<void> useServerData(OutboxItem item) async {
    await store.discardProductChanges(item.entityId);
    await reload();
    await sync();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
