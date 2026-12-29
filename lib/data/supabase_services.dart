import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../domain/contracts.dart';
import '../domain/models.dart';
import '../domain/records.dart';

const _timeout = Duration(seconds: 20);

class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this.client, this.store);

  final sb.SupabaseClient client;
  final LocalStore store;

  @override
  bool get isDemo => false;

  Future<AppUser?> _profile(String id) async {
    final row = await client
        .from('profiles')
        .select('id, name, role, active')
        .eq('id', id)
        .maybeSingle()
        .timeout(_timeout);
    if (row == null || row['active'] != true) return null;
    return AppUser.fromMap(row);
  }

  @override
  Future<AppUser?> restore() async {
    final id = client.auth.currentUser?.id;
    if (id == null) return null;
    try {
      final user = await _profile(id);
      if (user == null) {
        await signOut();
        return null;
      }
      await store.writeMeta('user', user.toMap());
      return user;
    } catch (_) {
      // Offline: pakai profil terakhir dari pengguna yang sama.
      final saved = await store.readMeta('user');
      return saved?['id'] == id ? AppUser.fromMap(saved!) : null;
    }
  }

  @override
  Future<AppUser> signIn(String email, String password) async {
    try {
      final response = await client.auth
          .signInWithPassword(email: email.trim(), password: password)
          .timeout(_timeout);
      final user = await _profile(response.user!.id);
      if (user == null) {
        await signOut();
        throw AuthException('Akun belum diberi hak akses oleh pemilik.');
      }
      await store.writeMeta('user', user.toMap());
      return user;
    } on AuthException {
      rethrow;
    } on sb.AuthException catch (e) {
      throw AuthException('Gagal masuk: ${e.message}');
    } catch (_) {
      throw AuthException('Tidak dapat menghubungi server. Cek internet.');
    }
  }

  @override
  Future<void> signOut() async {
    await store.writeMeta('user', {});
    try {
      await client.auth.signOut();
    } catch (_) {
      // Sesi lokal tetap terhapus walaupun sedang offline.
    }
  }
}

class SupabaseGateway implements RemoteGateway {
  SupabaseGateway(this.client);

  final sb.SupabaseClient client;

  @override
  bool get isEnabled => true;

  /// Kesalahan data (bukan gangguan jaringan atau sesi).
  bool _isRejection(String? code) =>
      code != null &&
      (code == 'P0001' ||
          code == '42501' ||
          code.startsWith('22') ||
          code.startsWith('23'));

  @override
  Future<PushResult> push(OutboxItem item) async {
    final function = switch (item.type) {
      OutboxType.sale => 'record_sale',
      OutboxType.product => 'upsert_product',
      OutboxType.stock => 'adjust_stock',
      OutboxType.category => 'set_category',
      OutboxType.purchase => 'record_purchase',
      OutboxType.contact => 'set_contact',
      OutboxType.expense => 'set_expense',
      OutboxType.setting => 'set_store_name',
    };
    try {
      final result = await client.rpc(function,
          params: {'payload': item.payload}).timeout(_timeout);
      // Hanya jawaban eksplisit ini yang dianggap konfirmasi server.
      return switch (result) {
        'accepted' => PushResult.accepted,
        'duplicate' => PushResult.duplicate,
        'conflict' => PushResult.conflict,
        _ => throw NetworkException(),
      };
    } on sb.PostgrestException catch (e) {
      if (_isRejection(e.code)) throw RejectedException(e.message);
      throw NetworkException();
    } on NetworkException {
      rethrow;
    } catch (_) {
      throw NetworkException();
    }
  }

  /// Membaca semua baris per halaman.
  Future<List<Map<String, dynamic>>> _all(
      Future<List<Map<String, dynamic>>> Function(int from, int to)
          page) async {
    const size = 500;
    final all = <Map<String, dynamic>>[];
    try {
      for (var from = 0;; from += size) {
        final rows = await page(from, from + size - 1).timeout(_timeout);
        all.addAll(rows);
        if (rows.length < size) return all;
      }
    } catch (_) {
      throw NetworkException();
    }
  }

  @override
  Future<List<Contact>> fetchContacts() async {
    final rows = await _all((from, to) =>
        client.from('contacts').select().order('id').range(from, to));
    return rows.map(Contact.fromMap).toList();
  }

  @override
  Future<List<Expense>> fetchExpenses() async {
    final rows = await _all((from, to) =>
        client.from('expenses').select().order('id').range(from, to));
    return rows.map(Expense.fromMap).toList();
  }

  @override
  Future<String?> fetchStoreName() async {
    try {
      final row = await client
          .from('store_settings')
          .select('name')
          .maybeSingle()
          .timeout(_timeout);
      return row?['name'] as String?;
    } catch (_) {
      throw NetworkException();
    }
  }

  @override
  Future<List<Sale>> fetchSales(DateTime from, DateTime to) async {
    final rows = await _all((first, last) => client
        .from('sales')
        .select('payload')
        .gte('sold_at', from.toUtc().toIso8601String())
        .lt('sold_at', to.toUtc().toIso8601String())
        .order('sold_at')
        .order('id')
        .range(first, last));
    return [
      for (final row in rows)
        Sale.fromMap({
          ...Map<String, Object?>.from(row['payload'] as Map),
          'status': SyncStatus.synced.name,
        }),
    ];
  }

  @override
  Future<List<Purchase>> fetchPurchases() async {
    final rows = await _all((from, to) => client
        .from('purchases')
        .select('payload')
        .order('bought_at')
        .order('id')
        .range(from, to));
    return [
      for (final row in rows)
        Purchase.fromMap({
          ...Map<String, Object?>.from(row['payload'] as Map),
          'status': SyncStatus.synced.name,
        }),
    ];
  }

  @override
  Future<List<String>> fetchCategories() async {
    try {
      final rows = await client
          .from('categories')
          .select('name')
          .eq('deleted', false)
          .timeout(_timeout);
      return [for (final row in rows) row['name'] as String];
    } catch (_) {
      throw NetworkException();
    }
  }

  @override
  Future<List<Product>> fetchProducts() async {
    const pageSize = 500;
    final all = <Product>[];
    try {
      for (var from = 0;; from += pageSize) {
        final rows = await client
            .from('products')
            .select()
            .order('id')
            .range(from, from + pageSize - 1)
            .timeout(_timeout);
        all.addAll(rows.map(Product.fromMap));
        if (rows.length < pageSize) return all;
      }
    } catch (_) {
      throw NetworkException();
    }
  }
}

class SupabaseUserAdmin implements UserAdmin {
  SupabaseUserAdmin(this.client);

  final sb.SupabaseClient client;

  Future<Map<String, dynamic>> _call(Map<String, Object?> body) async {
    try {
      final response = await client.functions
          .invoke('manage-users', body: body)
          .timeout(_timeout);
      return Map<String, dynamic>.from(response.data as Map);
    } on sb.FunctionException catch (e) {
      final details = e.details;
      throw UserAdminException(details is Map && details['error'] is String
          ? details['error'] as String
          : 'Server menolak permintaan (${e.status}).');
    } catch (_) {
      throw UserAdminException('Tidak dapat menghubungi server. Cek internet.');
    }
  }

  @override
  Future<List<Account>> list() async {
    final data = await _call({'action': 'list'});
    return [
      for (final u in data['users'] as List)
        Account(
          id: u['id'] as String,
          name: u['name'] as String,
          email: u['email'] as String,
          role: u['role'] == 'pemilik' ? UserRole.pemilik : UserRole.kasir,
          active: u['active'] as bool,
        ),
    ];
  }

  @override
  Future<void> create({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) =>
      _call({
        'action': 'create',
        'name': name,
        'email': email,
        'password': password,
        'role': role.name,
      });

  @override
  Future<void> update(String id,
          {required UserRole role, required bool active}) =>
      _call({'action': 'update', 'id': id, 'role': role.name, 'active': active});
}

class SupabaseAiService implements AiService {
  SupabaseAiService(this.client);

  final sb.SupabaseClient client;

  @override
  bool get isAvailable => true;

  @override
  Future<String> ask(String question) async {
    try {
      final response = await client.functions.invoke('ai-assistant',
          body: {'question': question}).timeout(const Duration(seconds: 90));
      final data = response.data;
      if (data is Map && data['answer'] is String) {
        return data['answer'] as String;
      }
      return 'Jawaban AI tidak dapat dibaca.';
    } catch (_) {
      return 'Asisten AI belum dapat dihubungi. Pastikan internet aktif dan '
          'fungsi ai-assistant sudah dipasang.';
    }
  }
}
