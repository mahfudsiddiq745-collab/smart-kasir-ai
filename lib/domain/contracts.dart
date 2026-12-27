/// Kontrak database lokal, cloud, login, dan AI.
/// Tampilan dan logika bisnis hanya bergantung pada file ini.
library;

import 'models.dart';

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

abstract class AiService {
  bool get isAvailable;
  Future<String> ask(String question);
}
