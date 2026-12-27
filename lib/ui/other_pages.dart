import 'package:flutter/material.dart';

import '../app/controller.dart';
import '../core/env.dart';
import '../core/theme.dart';
import '../domain/models.dart';
import 'menu.dart';

class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({super.key, required this.menu});

  final AppMenu menu;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(menu.icon, size: 64, color: AppColors.blue),
            const SizedBox(height: 12),
            Text(menu.label, style: Theme.of(context).textTheme.titleLarge),
            const Text('Dikerjakan pada tahap berikutnya.'),
          ],
        ),
      );
}

class AiPage extends StatefulWidget {
  const AiPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<AiPage> createState() => _AiPageState();
}

class _AiPageState extends State<AiPage> {
  final _question = TextEditingController();
  String _answer = '';
  bool _busy = false;

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    if (_busy || _question.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final answer = await widget.controller.ai.ask(_question.text.trim());
    if (mounted) {
      setState(() {
        _answer = answer;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final available = widget.controller.ai.isAvailable;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _question,
          enabled: available,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(
              hintText: 'Contoh: barang apa yang paling laris?'),
        ),
        FilledButton(
          onPressed: available && !_busy ? _ask : null,
          child: Text(_busy ? 'Menganalisis...' : 'Tanya'),
        ),
        const SizedBox(height: 16),
        SelectableText(available
            ? _answer
            : 'Asisten AI aktif setelah Supabase dikonfigurasi.'),
      ],
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(title: const Text('Nama toko'), subtitle: Text(Env.storeName)),
        ListTile(
          title: const Text('Database cloud'),
          subtitle: Text(controller.isCloud
              ? 'Supabase'
              : 'Belum dikonfigurasi (mode demo)'),
        ),
        ListTile(
          title: const Text('Printer'),
          subtitle: Text(controller.printer.description),
        ),
        const Divider(),
        ListTile(
          title: Text('Antrean sinkronisasi: ${controller.outbox.length}'),
        ),
        for (final item in controller.outbox)
          Card(
            child: ListTile(
              title: Text(switch (item.type) {
                OutboxType.sale => 'Penjualan ${item.entityId.substring(0, 8)}',
                OutboxType.product => 'Barang ${item.payload['name']}',
                OutboxType.stock => 'Stok ${item.payload['name']}',
                OutboxType.category => 'Kategori ${item.entityId}',
                OutboxType.purchase =>
                  'Pembelian ${item.entityId.substring(0, 8)}',
                OutboxType.contact => 'Kontak ${item.payload['name']}',
              }),
              subtitle: Text([
                syncLabel(item.status),
                if (item.error != null) item.error!,
              ].join(': ')),
              trailing: switch (item.status) {
                SyncStatus.failed => TextButton(
                    onPressed: () => controller.retry(item),
                    child: const Text('Coba lagi'),
                  ),
                SyncStatus.conflict when item.type == OutboxType.product =>
                  TextButton(
                    onPressed: () => controller.useServerData(item),
                    child: const Text('Pakai data server'),
                  ),
                _ => null,
              },
            ),
          ),
      ],
    );
  }
}
