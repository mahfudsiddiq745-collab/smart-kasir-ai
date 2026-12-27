import 'package:flutter/material.dart';

import '../app/controller.dart';
import '../domain/models.dart';

enum _Mode { masuk, keluar, hitung }

class StockPage extends StatefulWidget {
  const StockPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  String _query = '';

  Future<void> _change(Product product) async {
    final delta = await showDialog<int>(
      context: context,
      builder: (_) => _StockDialog(product: product),
    );
    if (delta != null && delta != 0) {
      await widget.controller.adjustStock(product.id, delta);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.controller.products
        .where((p) =>
            p.tracksStock &&
            '${p.name} ${p.barcode}'
                .toLowerCase()
                .contains(_query.toLowerCase()))
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Cari barang...',
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const Center(child: Text('Tidak ada barang berstok'))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  children: [
                    for (final p in list)
                      Card(
                        child: ListTile(
                          leading: Icon(p.isLowStock
                              ? Icons.warning_amber
                              : Icons.inventory_2),
                          title: Text(p.name),
                          subtitle: Text(p.isLowStock
                              ? 'Stok ${p.stock} (menipis)'
                              : 'Stok ${p.stock}'),
                          trailing: const Icon(Icons.edit),
                          onTap: () => _change(p),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _StockDialog extends StatefulWidget {
  const _StockDialog({required this.product});

  final Product product;

  @override
  State<_StockDialog> createState() => _StockDialogState();
}

class _StockDialogState extends State<_StockDialog> {
  _Mode _mode = _Mode.masuk;
  String _text = '';

  /// Selisih terhadap stok sekarang, atau null jika isian belum benar.
  int? get _delta {
    final n = int.tryParse(_text.trim());
    if (n == null || n < 0) return null;
    return switch (_mode) {
      _Mode.masuk => n,
      _Mode.keluar => n > widget.product.stock ? null : -n,
      _Mode.hitung => n - widget.product.stock,
    };
  }

  @override
  Widget build(BuildContext context) {
    final delta = _delta;
    return AlertDialog(
      title: Text(widget.product.name),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<_Mode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: _Mode.masuk, label: Text('Masuk')),
                ButtonSegment(value: _Mode.keluar, label: Text('Keluar')),
                ButtonSegment(value: _Mode.hitung, label: Text('Hitung')),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() => _mode = s.first),
            ),
            const SizedBox(height: 12),
            TextField(
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText:
                    _mode == _Mode.hitung ? 'Jumlah stok sebenarnya' : 'Jumlah',
              ),
              onChanged: (v) => setState(() => _text = v),
            ),
            const SizedBox(height: 8),
            Text(delta == null
                ? 'Stok sekarang ${widget.product.stock}'
                : 'Stok menjadi ${widget.product.stock + delta}'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed:
              delta == null ? null : () => Navigator.pop(context, delta),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
