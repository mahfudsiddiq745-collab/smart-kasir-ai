import 'package:flutter/material.dart';

import '../app/controller.dart';
import '../domain/models.dart';
import '../domain/printing.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _busy = false;

  AppController get c => widget.controller;

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) _message('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editName() async {
    var text = c.storeName;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nama toko'),
        content: TextFormField(
          initialValue: text,
          autofocus: true,
          maxLength: 40,
          onChanged: (v) => text = v,
          onFieldSubmitted: (v) => Navigator.pop(context, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) await c.saveStoreName(name);
  }

  Future<void> _choosePrinter() => _guard(() async {
        final devices = await c.printer.devices();
        if (!mounted) return;
        final chosen = await showDialog<PrinterDevice>(
          context: context,
          builder: (context) => SimpleDialog(
            title: const Text('Pilih printer'),
            children: [
              SimpleDialogOption(
                onPressed: () => Navigator.pop(
                    context, const PrinterDevice('', '')),
                child: const Text('Dialog cetak Android'),
              ),
              for (final d in devices)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, d),
                  child: Text('${d.name}\n${d.address}'),
                ),
              if (devices.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Belum ada printer. Pasangkan dulu di '
                      'Pengaturan Bluetooth HP.'),
                ),
            ],
          ),
        );
        if (chosen != null) await c.savePrinter(device: chosen);
      });

  Future<void> _testPrint() => _guard(() => c.testPrint());

  Future<void> _export() => _guard(() async {
        final complete = await c.exportExcel();
        if (mounted) {
          _message(complete
              ? 'File Excel dibuat.'
              : 'File dibuat, tetapi server tidak terjangkau: '
                  'data mungkin belum lengkap.');
        }
      });

  @override
  Widget build(BuildContext context) {
    final owner = c.user!.isOwner;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            title: const Text('Nama toko'),
            subtitle: Text(c.storeName),
            trailing: owner ? const Icon(Icons.edit) : null,
            onTap: owner ? _editName : null,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                title: const Text('Printer struk'),
                subtitle: Text(c.printerName.isEmpty
                    ? c.printer.description
                    : c.printerName),
                trailing: c.printer.supportsBluetooth
                    ? TextButton(
                        onPressed: _busy ? null : _choosePrinter,
                        child: const Text('Pilih'),
                      )
                    : null,
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedButton<PaperSize>(
                      segments: const [
                        ButtonSegment(
                            value: PaperSize.mm58, label: Text('58 mm')),
                        ButtonSegment(
                            value: PaperSize.mm80, label: Text('80 mm')),
                      ],
                      selected: {c.paperSize},
                      onSelectionChanged: (s) =>
                          c.savePrinter(size: s.first),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _testPrint,
                      icon: const Icon(Icons.print),
                      label: const Text('Tes cetak'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (owner) ...[
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.table_view),
              title: const Text('Unduh data ke Excel'),
              subtitle: const Text('Barang, penjualan, pembelian, '
                  'pengeluaran, dan kontak'),
              trailing: const Icon(Icons.download),
              onTap: _busy ? null : _export,
            ),
          ),
        ],
        const SizedBox(height: 12),
        ListTile(
          title: const Text('Database cloud'),
          subtitle: Text(
              c.isCloud ? 'Supabase' : 'Belum dikonfigurasi (mode demo)'),
        ),
        const Divider(),
        ListTile(title: Text('Antrean sinkronisasi: ${c.outbox.length}')),
        for (final item in c.outbox)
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
                OutboxType.expense => 'Pengeluaran ${item.payload['category']}',
                OutboxType.setting => 'Nama toko',
              }),
              subtitle: Text([
                syncLabel(item.status),
                if (item.error != null) item.error!,
              ].join(': ')),
              trailing: switch (item.status) {
                SyncStatus.failed => TextButton(
                    onPressed: () => c.retry(item),
                    child: const Text('Coba lagi'),
                  ),
                SyncStatus.conflict when item.type == OutboxType.product =>
                  TextButton(
                    onPressed: () => c.useServerData(item),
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
