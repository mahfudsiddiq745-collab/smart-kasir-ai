import 'contracts.dart';
import 'models.dart';

class SyncReport {
  const SyncReport({this.sent = 0, this.online = true});
  final int sent;
  final bool online;
}

class SyncService {
  SyncService(this.local, this.remote);

  final LocalStore local;
  final RemoteGateway remote;
  Future<SyncReport>? _running;

  /// Hanya satu proses sinkron yang berjalan pada satu waktu.
  Future<SyncReport> syncNow() =>
      _running ??= _run().whenComplete(() => _running = null);

  Future<SyncReport> _run() async {
    if (!remote.isEnabled) return const SyncReport(online: false);
    var sent = 0;
    // Jika sebuah produk bermasalah, perubahan berikutnya ditahan.
    final blocked = <String>{};
    try {
      for (final item in await local.outbox()) {
        final isProduct = item.type == OutboxType.product;
        // Perubahan stok menunggu barangnya berhasil tersimpan di server.
        final waitsForProduct = isProduct || item.type == OutboxType.stock;
        if (item.status != SyncStatus.pending) {
          if (isProduct) blocked.add(item.entityId);
          continue;
        }
        if (waitsForProduct && blocked.contains(item.entityId)) continue;
        try {
          final result = await remote.push(item);
          if (result == PushResult.conflict) {
            await local.updateOutbox(item.withStatus(
                SyncStatus.conflict, 'Data di server berbeda.'));
            if (isProduct) blocked.add(item.entityId);
          } else {
            await local.confirm(item);
            sent++;
          }
        } on RejectedException catch (e) {
          await local
              .updateOutbox(item.withStatus(SyncStatus.failed, e.message));
          if (isProduct) blocked.add(item.entityId);
        }
      }
      await local.mergeServerProducts(await remote.fetchProducts());
      await local.mergeServerCategories(await remote.fetchCategories());
      await local.mergeServerContacts(await remote.fetchContacts());
      await local.mergeServerExpenses(await remote.fetchExpenses());
      await local.mergeServerStoreName(await remote.fetchStoreName());
    } on NetworkException {
      return SyncReport(sent: sent, online: false);
    }
    return SyncReport(sent: sent);
  }
}
