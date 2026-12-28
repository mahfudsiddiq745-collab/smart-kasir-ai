import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../app/controller.dart';
import '../core/format.dart';
import '../domain/cart.dart';
import '../domain/models.dart';
import 'scanner_page.dart';

/// Halaman produk sementara: daftar, cari, tambah, dan ubah.
class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  String _query = '';
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();

  /// Barang yang dipilih lewat keyboard; -1 berarti belum ada.
  int _selected = -1;

  static const _rowHeight = 80.0;

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<Product> get _list => widget.controller.products
      .where((p) => '${p.name} ${p.category} ${p.barcode}'
          .toLowerCase()
          .contains(_query.toLowerCase()))
      .toList();

  void _onQuery(String value) {
    setState(() {
      _query = value;
      _selected = value.isEmpty ? -1 : 0;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _move(int step) {
    final count = _list.length;
    if (count == 0) return;
    setState(() {
      _selected =
          _selected < 0 ? 0 : (_selected + step).clamp(0, count - 1);
    });
    if (!_scroll.hasClients) return;
    // Gulir agar baris yang dipilih terlihat.
    final top = _selected * _rowHeight;
    final position = _scroll.position;
    if (top < position.pixels) {
      _scroll.jumpTo(top);
    } else if (top + _rowHeight > position.pixels + position.viewportDimension) {
      _scroll.jumpTo((top + _rowHeight - position.viewportDimension)
          .clamp(0.0, position.maxScrollExtent));
    }
  }

  /// Enter: ubah barang yang dipilih.
  void _editSelected() {
    final list = _list;
    if (!widget.controller.user!.isOwner) return;
    if (_selected >= 0 && _selected < list.length) _edit(list[_selected]);
  }

  Future<void> _edit(Product? product) async {
    final result = await showDialog<Product>(
      context: context,
      builder: (_) => _ProductDialog(
        product: product,
        others: widget.controller.products
            .where((p) => p.id != product?.id)
            .toList(),
        categories: widget.controller.categories,
      ),
    );
    if (result != null) await widget.controller.saveProduct(result);
    if (mounted) _searchFocus.requestFocus();
  }

  Future<void> _delete(Product product) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Hapus ${product.name}?'),
        content: const Text('Riwayat penjualan tetap tersimpan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yes == true) {
      await widget.controller.saveProduct(product.copyWith(deleted: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final owner = widget.controller.user!.isOwner;
    final list = _list;
    // Daftar bisa mengecil, misalnya setelah barang dihapus.
    if (_selected >= list.length) _selected = list.length - 1;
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
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                    _move(1),
                const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                    _move(-1),
                const SingleActivator(LogicalKeyboardKey.escape): () {
                  _search.clear();
                  _onQuery('');
                },
              },
              child: TextField(
                controller: _search,
                focusNode: _searchFocus,
                autofocus: MediaQuery.sizeOf(context).width >= 900,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Cari nama atau kategori...',
                ),
                onChanged: _onQuery,
                onEditingComplete: () {},
                onSubmitted: (_) {
                  _searchFocus.requestFocus();
                  _editSelected();
                },
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              itemExtent: _rowHeight,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final p = list[i];
                return Card(
                  color: i == _selected ? const Color(0xFFDCEEFF) : null,
                  shape: i == _selected
                      ? RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(
                              color: Color(0xFF1D6FD8), width: 2),
                        )
                      : null,
                  child: ListTile(
                    title: Text(p.name,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                        '${p.category} • '
                        '${p.tracksStock ? 'Stok ${p.stock}' : 'Jasa'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(rupiah(p.price)),
                        if (owner)
                          IconButton(
                            tooltip: 'Hapus barang',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _delete(p),
                          ),
                      ],
                    ),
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
  const _ProductDialog({
    this.product,
    required this.others,
    required this.categories,
  });

  final List<String> categories;

  final Product? product;
  final List<Product> others;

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
  late final _barcode = TextEditingController(text: widget.product?.barcode);
  late bool _tracksStock = widget.product?.tracksStock ?? true;

  @override
  void dispose() {
    for (final c in [_name, _category, _price, _cost, _stock, _barcode]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _marginInfo() {
    // Ikut berubah setiap harga jual atau modal diketik.
    return ListenableBuilder(
      listenable: Listenable.merge([_price, _cost]),
      builder: (context, _) {
        if (_price.text.isEmpty || _cost.text.isEmpty) {
          return const SizedBox.shrink();
        }
        final m = hitungMargin(
            parseRupiah(_price.text), parseRupiah(_cost.text));
        final loss = m.profit < 0;
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: loss ? Colors.red.shade50 : Colors.blue.shade50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${loss ? 'Rugi' : 'Untung'} ${rupiah(m.profit.abs())} per satuan',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: loss ? Colors.red : null,
                ),
              ),
              if (m.ofCost != null) Text('${persen(m.ofCost!)} dari modal'),
              if (m.ofPrice != null)
                Text('${persen(m.ofPrice!)} dari harga jual'),
            ],
          ),
        );
      },
    );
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

  Future<void> _scan() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const ScannerPage()),
    );
    if (code != null && mounted) _barcode.text = code;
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
        barcode: _barcode.text.trim(),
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
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextFormField(
                    controller: _barcode,
                    decoration: InputDecoration(
                      labelText: 'Barcode (boleh kosong)',
                      suffixIcon: IconButton(
                        tooltip: 'Scan dengan kamera',
                        icon: const Icon(Icons.qr_code_scanner),
                        onPressed: _scan,
                      ),
                    ),
                    validator: (v) {
                      final same = findByBarcode(widget.others, v ?? '');
                      return same == null
                          ? null
                          : 'Sudah dipakai ${same.name}';
                    },
                  ),
                ),
                _field(_category, 'Kategori'),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final name in widget.categories)
                        ActionChip(
                          label: Text(name),
                          onPressed: () => _category.text = name,
                        ),
                    ],
                  ),
                ),
                _field(_price, 'Harga jual', number: true),
                _field(_cost, 'Harga modal', number: true),
                _marginInfo(),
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
