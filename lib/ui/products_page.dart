import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../app/controller.dart';
import '../core/format.dart';
import '../domain/models.dart';

/// Halaman produk sementara: daftar, cari, tambah, dan ubah.
class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  String _query = '';

  Future<void> _edit(Product? product) async {
    final result = await showDialog<Product>(
      context: context,
      builder: (_) => _ProductDialog(product: product),
    );
    if (result != null) await widget.controller.saveProduct(result);
  }

  @override
  Widget build(BuildContext context) {
    final owner = widget.controller.user!.isOwner;
    final list = widget.controller.products
        .where((p) => '${p.name} ${p.category}'
            .toLowerCase()
            .contains(_query.toLowerCase()))
        .toList();
    return Scaffold(
      floatingActionButton: owner
          ? FloatingActionButton.extended(
              onPressed: () => _edit(null),
              icon: const Icon(Icons.add),
              label: const Text('Tambah barang'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Cari nama atau kategori...',
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final p = list[i];
                return Card(
                  child: ListTile(
                    title: Text(p.name),
                    subtitle: Text('${p.category} • '
                        '${p.tracksStock ? 'Stok ${p.stock}' : 'Jasa'}'),
                    trailing: Text(rupiah(p.price)),
                    onTap: owner ? () => _edit(p) : null,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductDialog extends StatefulWidget {
  const _ProductDialog({this.product});

  final Product? product;

  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.product?.name);
  late final _category = TextEditingController(text: widget.product?.category);
  late final _price =
      TextEditingController(text: widget.product?.price.toString());
  late final _cost =
      TextEditingController(text: widget.product?.cost.toString());
  late final _stock = TextEditingController(text: '0');
  late bool _tracksStock = widget.product?.tracksStock ?? true;

  @override
  void dispose() {
    for (final c in [_name, _category, _price, _cost, _stock]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(TextEditingController controller, String label,
      {bool number = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(labelText: label),
        validator: (v) =>
            v == null || v.trim().isEmpty ? '$label wajib diisi' : null,
      ),
    );
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final old = widget.product;
    Navigator.pop(
      context,
      Product(
        id: old?.id ?? const Uuid().v4(),
        name: _name.text.trim(),
        category: _category.text.trim(),
        price: parseRupiah(_price.text),
        cost: parseRupiah(_cost.text),
        stock: old?.stock ?? parseRupiah(_stock.text),
        minStock: old?.minStock ?? 5,
        tracksStock: _tracksStock,
        version: old?.version ?? 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.product == null ? 'Tambah barang' : 'Ubah barang'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              children: [
                const SizedBox(height: 8),
                _field(_name, 'Nama barang'),
                _field(_category, 'Kategori'),
                _field(_price, 'Harga jual', number: true),
                _field(_cost, 'Harga modal', number: true),
                SwitchListTile(
                  title: const Text('Hitung stok'),
                  subtitle: const Text('Matikan untuk jasa'),
                  value: _tracksStock,
                  onChanged: (v) => setState(() => _tracksStock = v),
                ),
                if (widget.product == null && _tracksStock)
                  _field(_stock, 'Stok awal', number: true),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _save, child: const Text('Simpan')),
      ],
    );
  }
}
