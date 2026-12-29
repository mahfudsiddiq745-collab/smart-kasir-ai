/// Kontrak database lokal, cloud, login, dan AI.
/// Tampilan dan logika bisnis hanya bergantung pada file ini.
library;

import 'models.dart';
import 'records.dart';

class StockException implements Exception {
  StockException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract class LocalStore {
  Future<List<Product>> products();
  Future<List<Sale>> sales();

  /// Menyimpan produk DAN antrean sinkron dalam satu transaksi.
  Future<void> saveProduct(Product product);

  /// Menyimpan penjualan, mengurangi stok, dan mengantre, secara atomik.
  Future<void> saveSale(Sale sale);

  /// Mencatat barang masuk/keluar sebagai selisih, lalu mengantre.
  Future<void> adjustStock(String productId, int delta);

  Future<List<String>> categories();
  Future<void> setCategory(String name, {required bool deleted});
  Future<void> mergeServerCategories(List<String> names);

  Future<List<Contact>> contacts();
  Future<void> saveContact(Contact contact);
  Future<void> mergeServerContacts(List<Contact> contacts);

  /// Menyimpan nama toko dan mengantre.
  Future<void> saveStoreName(String name);
  Future<void> mergeServerStoreName(String? name);

  Future<List<Expense>> expenses();
  Future<void> saveExpense(Expense expense);
  Future<void> mergeServerExpenses(List<Expense> expenses);

  Future<List<Purchase>> purchases();

  /// Menyimpan pembelian, menambah stok, dan mengantre, secara atomik.
  Future<void> savePurchase(Purchase purchase);

  /// Antrean yang belum dikonfirmasi server, urut dari yang terlama.
  Future<List<OutboxItem>> outbox();
  Future<void> updateOutbox(OutboxItem item);

  /// Dipanggil HANYA setelah server mengonfirmasi.
  Future<void> confirm(OutboxItem item);

  /// Membuang perubahan produk yang konflik agar memakai data server.
  Future<void> discardProductChanges(String productId);

  Future<void> mergeServerProducts(List<Product> products);

  /// Mengisi contoh barang tanpa antrean (mode demo).
  Future<void> seed(List<Product> products);

  Future<Map<String, Object?>?> readMeta(String key);
  Future<void> writeMeta(String key, Map<String, Object?> value);
}

enum PushResult { accepted, duplicate, conflict }

/// Gangguan sementara: antrean tetap disimpan dan dicoba lagi.
class NetworkException implements Exception {}

/// Server menolak data: perlu diperiksa pengguna.
class RejectedException implements Exception {
  RejectedException(this.message);
  final String message;
}

abstract class RemoteGateway {
  bool get isEnabled;
  Future<PushResult> push(OutboxItem item);
  Future<List<Product>> fetchProducts();
  Future<List<String>> fetchCategories();
  Future<List<Contact>> fetchContacts();
  Future<List<Sale>> fetchSales(DateTime from, DateTime to);
  Future<List<Purchase>> fetchPurchases();
  Future<List<Expense>> fetchExpenses();
  Future<String?> fetchStoreName();
}

class AuthException implements Exception {
  AuthException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract class AuthService {
  bool get isDemo;
  Future<AppUser?> restore();
  Future<AppUser> signIn(String email, String password);
  Future<void> signOut();
}

class Account {
  const Account({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.active,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final bool active;
}

class UserAdminException implements Exception {
  UserAdminException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Kelola akun lewat backend. Hanya untuk pemilik dan saat online.
abstract class UserAdmin {
  Future<List<Account>> list();
  Future<void> create({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  });
  Future<void> update(String id,
      {required UserRole role, required bool active});
}

abstract class AiService {
  bool get isAvailable;
  Future<String> ask(String question);
}
