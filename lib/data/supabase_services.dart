import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../domain/contracts.dart';
import '../domain/models.dart';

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
