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

  Future<void> _edit(Product? product, {String barcode = ''}) async {
    await showProductForm(context, widget.controller,
        product: product, barcode: barcode);
    if (!mounted) return;
    _searchFocus.requestFocus();
    // Ditandai agar scan berikutnya mengganti teks lama.
    _search.selection =
        TextSelection(baseOffset: 0, extentOffset: _search.text.length);
  }

  /// Enter atau scan di kotak pencarian.
  void _submit(String text) {
    _searchFocus.requestFocus();
    if (!widget.controller.user!.isOwner) return;
    final code = text.trim();
    final found = findByBarcode(widget.controller.products, code);
    final unknown = found == null && RegExp(r'^\d{6,}$').hasMatch(code);
    if (found == null && !unknown) return _editSelected();
    _search.clear();
    _onQuery('');
    // Barcode baru langsung membuka form tambah barang.
    _edit(found, barcode: unknown ? code : '');
  }

  Future<void> _scanSearch() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const ScannerPage()),
    );
    if (code == null || !mounted) return;
    _search.text = code;
    _onQuery(code);
    _submit(code);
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
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Scan barcode atau cari nama...',
                  suffixIcon: IconButton(
                    tooltip: 'Scan dengan kamera',
                    icon: const Icon(Icons.qr_code_scanner),
                    onPressed: _scanSearch,
                  ),
                ),
                onChanged: _onQuery,
                onEditingComplete: () {},
                onSubmitted: _submit,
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
                        '${p.barcode.isEmpty ? 'Tanpa barcode' : p.barcode} • '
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

/// Membuka formulir barang lalu menyimpannya. Dipakai Data Barang dan Kasir.
/// Mengembalikan barang yang disimpan, atau null jika dibatalkan.
Future<Product?> showProductForm(
  BuildContext context,
  AppController controller, {
  Product? product,
  String barcode = '',
  int initialStock = 0,
}) async {
  final result = await showDialog<Object>(
    context: context,
    builder: (_) => _ProductDialog(
      product: product,
      barcode: barcode,
      initialStock: initialStock,
      others:
          controller.products.where((p) => p.id != product?.id).toList(),
      categories: controller.categories,
    ),
  );
  if (!context.mounted) return null;
  if (result is _OpenExisting) {
    return showProductForm(context, controller, product: result.product);
  }
  if (result is! Product) return null;
  await controller.saveProduct(result);
  return result;
}

/// Hasil dialog: pengguna ingin mengubah barang yang sudah terdaftar.
class _OpenExisting {
  const _OpenExisting(this.product);
  final Product product;
}

class _ProductDialog extends StatefulWidget {
  const _ProductDialog({
    this.product,
    this.barcode = '',
    this.initialStock = 0,
    required this.others,
    required this.categories,
  });

  final List<String> categories;

  /// Barcode awal untuk barang baru.
  final String barcode;

  final int initialStock;

  final Product? product;
  final List<Product> others;

  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.product?.name);
  late String? _category = widget.product?.category;
  late final _price =
      TextEditingController(text: widget.product?.price.toString());
  late final _cost =
      TextEditingController(text: widget.product?.cost.toString());
  late final _stock =
      TextEditingController(text: '${widget.initialStock}');
  late final _barcode =
      TextEditingController(text: widget.product?.barcode ?? widget.barcode);
  final _nameFocus = FocusNode();
  int _categoryRevision = 0;
  late bool _tracksStock = widget.product?.tracksStock ?? true;

  @override
  void dispose() {
    for (final c in [_name, _price, _cost, _stock, _barcode]) {
      c.dispose();
    }
    _nameFocus.dispose();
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
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: loss ? Colors.red.shade50 : Colors.blue.shade50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            [
              '${loss ? 'Rugi' : 'Untung'} ${rupiah(m.profit.abs())}',
              if (m.ofCost != null) '${persen(m.ofCost!)} dari modal',
              if (m.ofPrice != null) '${persen(m.ofPrice!)} dari harga jual',
            ].join(' • '),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: loss ? Colors.red : null,
            ),
          ),
        );
      },
    );
  }

  /// Penanda pilihan "Kategori baru" (bukan nama kategori).
  static const _newCategory = '\u0000baru';

  Widget _categoryField() {
    final names = <String>{
      ...widget.categories,
      if (widget.categories.isEmpty) ...[
        'ATK',
        'Makanan',
        'Minuman',
        'Fotokopi',
      ],
      if (_category != null) _category!,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DropdownButtonFormField<String>(
        // Key baru agar pilihan yang diubah dari kode ikut tampil.
        key: ValueKey('$_category-$_categoryRevision'),
        isExpanded: true,
        initialValue: _category,
        decoration: const InputDecoration(labelText: 'Kategori'),
        hint: const Text('Pilih kategori'),
        items: [
          for (final name in names)
            DropdownMenuItem(
              value: name,
              child: Text(name, overflow: TextOverflow.ellipsis),
            ),
          const DropdownMenuItem(
            value: _newCategory,
            child: Text('+ Kategori baru'),
          ),
        ],
        onChanged: (value) {
          if (value == _newCategory) {
            _addCategory();
          } else {
            setState(() => _category = value);
          }
        },
        validator: (v) =>
            v == null || v == _newCategory ? 'Pilih kategori' : null,
      ),
    );
  }

  Future<void> _addCategory() async {
    var text = '';
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kategori baru'),
        content: TextFormField(
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Nama kategori'),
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
            child: const Text('Pakai'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    // Jika dibatalkan, pilihan kembali ke semula.
    setState(() {
      _categoryRevision++;
      if (name != null && name.isNotEmpty) _category = name;
    });
  }

  Widget _barcodeField() {
    final isNew = widget.product == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: _barcode,
          autofocus: isNew && widget.barcode.isEmpty,
          decoration: InputDecoration(
            labelText: 'Barcode (wajib)',
            suffixIcon: IconButton(
              tooltip: 'Scan dengan kamera',
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: _scan,
            ),
          ),
          // Alat scanner menekan Enter: lanjut ke nama barang.
          onEditingComplete: () {},
          onFieldSubmitted: (v) {
            if (findByBarcode(widget.others, v) == null) {
              _nameFocus.requestFocus();
            }
          },
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Barcode wajib diisi';
            final same = findByBarcode(widget.others, v);
            return same == null ? null : 'Sudah dipakai ${same.name}';
          },
        ),
        // Muncul begitu barcode yang diketik/scan sudah terdaftar.
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _barcode,
          builder: (context, value, _) {
            final same = findByBarcode(widget.others, value.text);
            if (same == null) {
              return isNew || value.text.trim().isEmpty
                  ? TextButton.icon(
                      style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact),
                      onPressed: () => _barcode.text =
                          makeBarcode(widget.others, DateTime.now()),
                      icon: const Icon(Icons.auto_fix_high),
                      label: const Text('Buat kode otomatis'),
                    )
                  : const SizedBox(height: 8);
            }
            return Card(
              color: Colors.orange.shade50,
              margin: const EdgeInsets.symmetric(vertical: 8),
              child: ListTile(
                leading: const Icon(Icons.warning_amber),
                title: Text('Sudah terdaftar: ${same.name}'),
                subtitle: Text('${rupiah(same.price)} • '
                    '${same.tracksStock ? 'Stok ${same.stock}' : 'Jasa'}'),
                trailing: TextButton(
                  onPressed: () =>
                      Navigator.pop(context, _OpenExisting(same)),
                  child: const Text('Ubah'),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _field(TextEditingController controller, String label,
      {bool number = false, FocusNode? focus, bool autofocus = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextFormField(
        controller: controller,
        focusNode: focus,
        autofocus: autofocus,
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
        category: _category!,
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
    final title = widget.product == null ? 'Tambah barang' : 'Ubah barang';
    final identity = [
      _barcodeField(),
      _field(_name, 'Nama barang',
          focus: _nameFocus,
          autofocus: widget.product == null && widget.barcode.isNotEmpty),
      _categoryField(),
    ];
    final pricing = [
      _field(_cost, 'Harga modal', number: true),
      _field(_price, 'Harga jual', number: true),
      _marginInfo(),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: const Text('Hitung stok (matikan untuk jasa)'),
        value: _tracksStock,
        onChanged: (v) => setState(() => _tracksStock = v),
      ),
      if (widget.product == null && _tracksStock)
        _field(_stock, 'Stok awal', number: true),
    ];
    final cancel = TextButton(
      onPressed: () => Navigator.pop(context),
      child: const Text('Batal'),
    );
    final save = FilledButton(onPressed: _save, child: const Text('Simpan'));
    final wide = MediaQuery.sizeOf(context).width >= 700;

    Widget form(Widget child) => Theme(
          data: Theme.of(context).copyWith(
            inputDecorationTheme: Theme.of(context)
                .inputDecorationTheme
                .copyWith(isDense: true),
          ),
          // Tetap bisa digulir jika keyboard menutupi layar.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Form(key: _form, child: child),
          ),
        );

    Widget column(List<Widget> children) => FocusTraversalGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        );

    if (!wide) {
      return Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(title: Text(title)),
          body: form(column([...identity, ...pricing])),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                  16, 8, 16, 8 + MediaQuery.viewInsetsOf(context).bottom),
              child: Row(
                children: [
                  cancel,
                  const SizedBox(width: 12),
                  Expanded(child: save),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child:
                  Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            Flexible(
              child: form(Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: column(identity)),
                  const SizedBox(width: 16),
                  Expanded(child: column(pricing)),
                ],
              )),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [cancel, const SizedBox(width: 12), save],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
