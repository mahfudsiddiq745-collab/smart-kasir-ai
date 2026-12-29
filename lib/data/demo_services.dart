/// Dipakai saat Supabase belum dikonfigurasi.
library;

import '../domain/contracts.dart';
import '../domain/models.dart';
import '../domain/records.dart';

class DemoAuthService implements AuthService {
  DemoAuthService(this.store);

  final LocalStore store;
  static const password = 'demo1234';

  @override
  bool get isDemo => true;

  @override
  Future<AppUser?> restore() async {
    final saved = await store.readMeta('user');
    return saved == null || saved['id'] == null
        ? null
        : AppUser.fromMap(saved);
  }

  @override
  Future<AppUser> signIn(String email, String pass) async {
    final name = email.trim().toLowerCase();
    if (pass != password ||
        (name != 'pemilik@demo.local' && name != 'kasir@demo.local')) {
      throw AuthException('Email atau kata sandi salah.');
    }
    final owner = name.startsWith('pemilik');
    final user = AppUser(
      id: owner ? 'demo-pemilik' : 'demo-kasir',
      name: owner ? 'Pemilik Demo' : 'Kasir Demo',
      role: owner ? UserRole.pemilik : UserRole.kasir,
    );
    await store.writeMeta('user', user.toMap());
    return user;
  }

  @override
  Future<void> signOut() => store.writeMeta('user', {});
}

class OfflineGateway implements RemoteGateway {
  @override
  bool get isEnabled => false;

  @override
  Future<PushResult> push(OutboxItem item) => throw NetworkException();

  @override
  Future<List<Product>> fetchProducts() => throw NetworkException();

  @override
  Future<List<String>> fetchCategories() => throw NetworkException();

  @override
  Future<List<Contact>> fetchContacts() => throw NetworkException();

  @override
  Future<List<Sale>> fetchSales(DateTime from, DateTime to) =>
      throw NetworkException();

  @override
  Future<List<Purchase>> fetchPurchases() => throw NetworkException();

  @override
  Future<List<Expense>> fetchExpenses() => throw NetworkException();

  @override
  Future<String?> fetchStoreName() => throw NetworkException();
}

class UnavailableAiService implements AiService {
  @override
  bool get isAvailable => false;

  @override
  Future<String> ask(String question) async =>
      'Asisten AI membutuhkan koneksi Supabase.';
}

const demoProducts = [
  Product(id: '00000000-0000-4000-8000-000000000001', name: 'Pulpen Hitam', category: 'ATK', price: 3000, cost: 2000, stock: 50),
  Product(id: '00000000-0000-4000-8000-000000000002', name: 'Buku Tulis 38 Lembar', category: 'ATK', price: 5000, cost: 3500, stock: 40),
  Product(id: '00000000-0000-4000-8000-000000000003', name: 'Air Mineral 600 ml', category: 'Minuman', price: 4000, cost: 2500, stock: 24),
  Product(id: '00000000-0000-4000-8000-000000000004', name: 'Keripik Singkong', category: 'Makanan', price: 8000, cost: 5500, stock: 4),
  Product(id: '00000000-0000-4000-8000-000000000005', name: 'Fotokopi per Lembar', category: 'Fotokopi', price: 300, cost: 150, stock: 0, tracksStock: false),
];
