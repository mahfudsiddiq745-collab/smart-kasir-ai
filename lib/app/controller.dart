import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../domain/cart.dart';
import '../domain/contracts.dart';
import '../domain/models.dart';
import '../domain/printing.dart';
import '../domain/sync_service.dart';

/// Penghubung antara tampilan dan logika bisnis.
class AppController extends ChangeNotifier {
  AppController({
    required this.store,
    required this.auth,
    required RemoteGateway gateway,
    required this.ai,
    required this.printer,
  })  : isCloud = gateway.isEnabled,
        _sync = SyncService(store, gateway);

  final LocalStore store;
  final AuthService auth;
  final AiService ai;
  final PrinterService printer;
  final bool isCloud;
  final SyncService _sync;
  Timer? _timer;

  AppUser? user;
  List<Product> products = [];
  List<String> categories = [];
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

  Future<Sale> checkout(int paid) async {
    final sale = Sale(
      id: const Uuid().v4(),
      createdAt: DateTime.now(),
      cashierId: user!.id,
      items: cart.toItems(),
      paid: paid,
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
