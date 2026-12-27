import 'package:flutter/material.dart';

import '../app/controller.dart';
import '../core/format.dart';
import '../domain/contracts.dart';
import '../domain/models.dart';
import '../domain/records.dart';

class PurchasesPage extends StatefulWidget {
  const PurchasesPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<PurchasesPage> createState() => _PurchasesPageState();
}

class _PurchasesPageState extends State<PurchasesPage> {
  late Future<List<Purchase>> _history = widget.controller.purchaseHistory();

  Future<void> _add() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
          builder: (_) => _PurchaseForm(controller: widget.controller)),
    );
    if (saved == true && mounted) {
      setState(() {
        _history = widget.controller.purchaseHistory();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Pembelian baru'),
      ),
      body: FutureBuilder<List<Purchase>>(
        future: _history,
        builder: (context, snapshot) {
          final list = snapshot.data;
          if (list == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (list.isEmpty) {
            return const Center(child: Text('Belum ada pembelian.'));
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
            children: [
              for (final p in list)
                Card(
                  child: ExpansionTile(
                    title: Text(rupiah(p.total)),
                    subtitle: Text([
                      tanggalJam(p.createdAt),
                      if (p.supplierName.isNotEmpty) p.supplierName,
                      if (p.status != SyncStatus.synced) syncLabel(p.status),
                    ].join(' • ')),
                    children: [
                      for (final i in p.items)
                        ListTile(
                          title: Text(i.name),
                          subtitle: Text('${i.qty} x ${rupiah(i.cost)}'),
                          trailing: Text(rupiah(i.subtotal)),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PurchaseForm extends StatefulWidget {
  const _PurchaseForm({required this.controller});

  final AppController controller;

  @override
  State<_PurchaseForm> createState() => _PurchaseFormState();
}

class _PurchaseFormState extends State<_PurchaseForm> {
  final List<PurchaseItem> _items = [];
  String _supplier = '';
  bool _busy = false;

  int get _total => _items.fold(0, (sum, i) => sum + i.subtotal);

  Future<void> _addItem() async {
    final item = await showDialog<PurchaseItem>(
      context: context,
      builder: (_) => _ItemDialog(
        products:
            widget.controller.products.where((p) => p.tracksStock).toList(),
      ),
    );
    if (item != null) setState(() => _items.add(item));
  }

  Future<void> _save() async {
    if (_busy || _items.isEmpty) return;
    setState(() => _busy = true);
    try {
      await widget.controller.savePurchase(_supplier, _items);
      if (mounted) Navigator.pop(context, true);
    } on StockException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final suppliers = widget.controller.contactsOf(ContactKind.supplier);
    return Scaffold(
      appBar: AppBar(title: const Text('Pembelian baru')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _supplier,
            decoration: const InputDecoration(labelText: 'Supplier'),
            items: [
              const DropdownMenuItem(value: '', child: Text('Tanpa supplier')),
              for (final name in {for (final s in suppliers) s.name})
                DropdownMenuItem(value: name, child: Text(name)),
            ],
            onChanged: (v) => _supplier = v ?? '',
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < _items.length; i++)
            Card(
              child: ListTile(
                title: Text(_items[i].name),
                subtitle:
                    Text('${_items[i].qty} x ${rupiah(_items[i].cost)}'),
                trailing: IconButton(
                  tooltip: 'Buang',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _items.removeAt(i)),
                ),
              ),
            ),
          OutlinedButton.icon(
            onPressed: _addItem,
            icon: const Icon(Icons.add),
            label: const Text('Tambah barang'),
          ),
          const SizedBox(height: 16),
          Text('Total: ${rupiah(_total)}',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _items.isEmpty || _busy ? null : _save,
            child: const Text('SIMPAN PEMBELIAN'),
          ),
        ],
      ),
    );
  }
}

class _ItemDialog extends StatefulWidget {
  const _ItemDialog({required this.products});

  final List<Product> products;

  @override
  State<_ItemDialog> createState() => _ItemDialogState();
}

class _ItemDialogState extends State<_ItemDialog> {
  Product? _product;
  final _qty = TextEditingController();
  final _cost = TextEditingController();

  @override
  void dispose() {
    _qty.dispose();
    _cost.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final qty = int.tryParse(_qty.text.trim()) ?? 0;
    return AlertDialog(
      title: const Text('Barang dibeli'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<Product>(
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Barang'),
                items: [
                  for (final p in widget.products)
                    DropdownMenuItem(
                      value: p,
                      child: Text(p.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (p) => setState(() {
                  _product = p;
                  _cost.text = '${p?.cost ?? 0}';
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _qty,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Jumlah'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _cost,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Harga beli per satuan'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _product == null || qty <= 0
              ? null
              : () => Navigator.pop(
                    context,
                    PurchaseItem(
                      productId: _product!.id,
                      name: _product!.name,
                      qty: qty,
                      cost: parseRupiah(_cost.text),
                    ),
                  ),
          child: const Text('Tambah'),
        ),
      ],
    );
  }
}
