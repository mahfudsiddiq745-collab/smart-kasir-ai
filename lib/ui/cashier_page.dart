import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/controller.dart';
import '../core/format.dart';
import '../domain/cart.dart';
import '../domain/contracts.dart';
import '../domain/models.dart';
import '../domain/printing.dart';
import '../domain/records.dart';
import 'beep.dart';
import 'f8_shortcut.dart';
import 'products_page.dart';
import 'receipt_dialog.dart';
import 'scanner_page.dart';

class CashierPage extends StatefulWidget {
  const CashierPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<CashierPage> createState() => _CashierPageState();
}

class _CashierPageState extends State<CashierPage> {
  String _query = '';
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();

  /// Barang yang dipilih lewat keyboard; -1 berarti belum ada.
  int _selected = -1;
  int _columns = 1;

  static const _cardExtent = 220.0;
  static const _cardHeight = 136.0;
  static const _gap = 8.0;
  static const _padding = 12.0;

  AppController get c => widget.controller;

  /// Server hanya mengizinkan pemilik menambah barang.
  bool get _owner => c.user?.isOwner ?? false;

  bool _adding = false;

  /// Barang belum terdaftar: isi formulir, lalu langsung masuk keranjang.
  Future<void> _newProduct(String barcode) async {
    if (_adding) return;
    _adding = true;
    final saved = await showProductForm(context, c,
        barcode: barcode, initialStock: 1);
    _adding = false;
    if (!mounted) return;
    if (saved != null) {
      var ok = false;
      for (final product in c.products) {
        if (product.id != saved.id) continue;
        c.changeCart((cart) => ok = cart.add(product));
      }
      _clearSearch();
      _message(ok
          ? '${saved.name} tersimpan dan masuk keranjang.'
          : '${saved.name} tersimpan, tetapi stoknya tidak cukup.');
    }
    _searchFocus.requestFocus();
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<Product> get _found => c.products
      .where((p) => '${p.name} ${p.barcode}'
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

  void _clearSearch() {
    _search.clear();
    _onQuery('');
  }

  /// Tombol arah: [step] 1 = kanan/kiri, jumlah kolom = bawah/atas.
  void _move(int step) {
    final count = _found.length;
    if (count == 0) return;
    setState(() {
      if (_selected < 0) {
        _selected = 0;
      } else if (_selected + step >= 0 && _selected + step < count) {
        _selected += step;
      }
    });
    _showSelected();
  }

  /// Menggulir daftar agar barang yang dipilih terlihat.
  void _showSelected() {
    if (!_scroll.hasClients) return;
    final top = (_selected ~/ _columns) * (_cardHeight + _gap);
    final bottom = top + _cardHeight + _padding * 2;
    final position = _scroll.position;
    if (top < position.pixels) {
      _scroll.jumpTo(top);
    } else if (bottom > position.pixels + position.viewportDimension) {
      _scroll.jumpTo((bottom - position.viewportDimension)
          .clamp(0.0, position.maxScrollExtent));
    }
  }

  /// Menambah barang dari barcode dan mengembalikan pesan hasilnya.
  String _addByCode(String code) {
    final product = findByBarcode(c.products, code);
    if (product == null) {
      beep(success: false);
      return 'Barcode $code belum terdaftar.';
    }
    var ok = true;
    c.changeCart((cart) => ok = cart.add(product));
    beep(success: ok);
    return ok
        ? '${product.name} masuk keranjang (${c.cart.count} item).'
        : 'Stok ${product.name} tidak cukup.';
  }

  /// Alat scanner USB/Bluetooth mengetik kode lalu menekan Enter.
  void _submitSearch(String text) {
    if (findByBarcode(c.products, text) != null) {
      _message(_addByCode(text));
      _clearSearch();
    } else if (RegExp(r'^\d{6,}$').hasMatch(text.trim())) {
      beep(success: false);
      _clearSearch();
      if (_owner) {
        _newProduct(text.trim());
        return;
      }
      _message('Barcode ${text.trim()} belum terdaftar.');
    } else {
      final found = _found;
      if (_selected >= 0 && _selected < found.length) {
        _add(found[_selected]);
        // Teks ditandai: Enter menambah lagi, mengetik mencari yang baru.
        _search.selection =
            TextSelection(baseOffset: 0, extentOffset: _search.text.length);
      }
    }
    _searchFocus.requestFocus();
  }

  Future<void> _openScanner() async {
    final unknown = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ScannerPage(
          onCode: _addByCode,
          stopOn: _owner
              ? (code) => findByBarcode(c.products, code) == null
              : null,
        ),
      ),
    );
    if (unknown == null || !mounted) return;
    beep(success: false);
    await _newProduct(unknown);
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pay() async {
    final sale = await showDialog<Sale>(
      context: context,
      builder: (_) => _PaymentDialog(controller: c),
    );
    if (sale == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => ReceiptDialog(
        controller: c,
        sale: sale,
        title: 'Transaksi tersimpan di perangkat',
        closeLabel: 'Transaksi baru (F8)',
      ),
    );
    if (!mounted) return;
    _clearSearch();
    _searchFocus.requestFocus();
  }

  void _payByKey() {
    if (!c.cart.isEmpty) _pay();
  }

  Widget _cart({VoidCallback? onPay}) {
    return Column(
      children: [
        Expanded(
          child: c.cart.isEmpty
              ? const Center(child: Text('Keranjang kosong'))
              : ListView(
                  children: [
                    for (final line in c.cart.lines)
                      ListTile(
                        title: Text(line.product.name),
                        subtitle: Text(rupiah(line.subtotal)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Kurangi',
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: () => c.changeCart((cart) => cart
                                  .setQty(line.product, line.qty - 1)),
                            ),
                            TextButton(
                              onPressed: () => _editQty(line.product, line.qty),
                              child: Text('${line.qty}'),
                            ),
                            IconButton(
                              tooltip: 'Tambah',
                              icon: const Icon(Icons.add_circle_outline),
                              onPressed: () => _add(line.product),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Total: ${rupiah(c.cart.total)}',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: c.cart.isEmpty ? null : onPay ?? _pay,
                child: const Text('BAYAR (F8)'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _add(Product product) {
    var ok = true;
    c.changeCart((cart) => ok = cart.add(product));
    if (!ok) _message('Stok ${product.name} tidak cukup.');
  }

  /// Untuk jumlah besar, misalnya fotokopi 250 lembar.
  Future<void> _editQty(Product product, int current) async {
    var text = '$current';
    final qty = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(product.name),
        content: TextFormField(
          initialValue: text,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Jumlah'),
          onChanged: (v) => text = v,
          onFieldSubmitted: (v) => Navigator.pop(context, int.tryParse(v)),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context, int.tryParse(text)),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (qty == null || !mounted) return;
    var ok = true;
    c.changeCart((cart) => ok = cart.setQty(product, qty));
    if (!ok) _message('Stok ${product.name} tidak cukup.');
  }

  Future<void> _openCart() async {
    final pay = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => FractionallySizedBox(
        heightFactor: 0.8,
        child: ListenableBuilder(
          listenable: c,
          builder: (_, __) => _cart(onPay: () => Navigator.pop(sheet, true)),
        ),
      ),
    );
    if (pay == true && mounted) await _pay();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final found = _found;
    // Daftar bisa mengecil, misalnya setelah sinkronisasi.
    if (_selected >= found.length) _selected = found.length - 1;

    final catalog = Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                  _move(1),
              const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                  _move(-1),
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  _move(_columns),
              const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                  _move(-_columns),
              const SingleActivator(LogicalKeyboardKey.escape): _clearSearch,
            },
            child: TextField(
            controller: _search,
            focusNode: _searchFocus,
            autofocus: wide,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Cari atau scan barang...',
              suffixIcon: IconButton(
                tooltip: 'Scan dengan kamera',
                icon: const Icon(Icons.qr_code_scanner),
                onPressed: _openScanner,
              ),
            ),
            onChanged: _onQuery,
            onEditingComplete: () {},
            onSubmitted: _submitSearch,
            ),
          ),
        ),
        Expanded(
          child: found.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Barang tidak ditemukan'),
                      if (_owner) ...[
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => _newProduct(
                              RegExp(r'^\d{6,}$').hasMatch(_query.trim())
                                  ? _query.trim()
                                  : ''),
                          icon: const Icon(Icons.add),
                          label: const Text('Tambah barang'),
                        ),
                      ],
                    ],
                  ),
                )
              : LayoutBuilder(builder: (context, box) {
                  _columns = ((box.maxWidth - _padding * 2) /
                          (_cardExtent + _gap))
                      .ceil()
                      .clamp(1, 100);
                  return GridView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.all(_padding),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: _columns,
                    mainAxisExtent: _cardHeight,
                    mainAxisSpacing: _gap,
                    crossAxisSpacing: _gap,
                  ),
                  itemCount: found.length,
                  itemBuilder: (_, i) {
                    final p = found[i];
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      color: i == _selected ? const Color(0xFFDCEEFF) : null,
                      shape: i == _selected
                          ? RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: const BorderSide(
                                  color: Color(0xFF1D6FD8), width: 3),
                            )
                          : null,
                      child: InkWell(
                        // Fokus tetap di pencarian agar keyboard terus bekerja.
                        canRequestFocus: false,
                        onTap: () {
                          _add(p);
                          if (wide) _searchFocus.requestFocus();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(p.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis),
                              Text(rupiah(p.price),
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                              Text(p.tracksStock ? 'Stok ${p.stock}' : 'Jasa'),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
                }),
        ),
      ],
    );

    if (wide) {
      return F8Shortcut(
        onPressed: _payByKey,
        child: Row(
          children: [
            Expanded(child: catalog),
            SizedBox(width: 360, child: Material(child: _cart())),
          ],
        ),
      );
    }
    final narrow = Column(
      children: [
        Expanded(child: catalog),
        Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: c.cart.isEmpty ? null : _openCart,
              icon: const Icon(Icons.shopping_basket),
              label: Text('${c.cart.count} item • ${rupiah(c.cart.total)}'),
            ),
          ),
        ),
      ],
    );
    return F8Shortcut(onPressed: _payByKey, child: narrow);
  }
}

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({required this.controller});

  final AppController controller;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  final _paid = TextEditingController();
  bool _busy = false;
  String? _error;
  String _customer = '';

  @override
  void dispose() {
    _paid.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return; // Mencegah tombol ditekan dua kali.
    setState(() => _busy = true);
    try {
      final sale = await widget.controller
          .checkout(parseRupiah(_paid.text), customerName: _customer);
      if (mounted) Navigator.pop(context, sale);
    } on StockException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Transaksi gagal disimpan: $e';
        });
      }
    }
  }

  /// Enter di kotak uang diterima.
  void _submitPaid(String text) {
    final total = widget.controller.cart.total;
    final paid = parseRupiah(text);
    String? error;
    if (findByBarcode(widget.controller.products, text) != null ||
        paid > total + 1000000) {
      // Kemungkinan alat scan mengetik barcode ke kotak uang.
      error = 'Periksa jumlah uang';
    } else if (paid < total) {
      error = 'Uang masih kurang';
    }
    if (error == null) {
      _save();
      return;
    }
    setState(() => _error = error);
    _paid.selection =
        TextSelection(baseOffset: 0, extentOffset: _paid.text.length);
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.controller.cart.total;
    final change = parseRupiah(_paid.text) - total;
    final customers = {
      for (final c in widget.controller.contactsOf(ContactKind.pelanggan))
        c.name,
    };
    final dialog = AlertDialog(
      scrollable: true,
      title: Text('Total ${rupiah(total)}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (customers.isNotEmpty) ...[
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _customer,
              decoration: const InputDecoration(labelText: 'Pelanggan'),
              items: [
                const DropdownMenuItem(value: '', child: Text('Umum')),
                for (final name in customers)
                  DropdownMenuItem(value: name, child: Text(name)),
              ],
              onChanged: (v) => _customer = v ?? '',
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _paid,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Uang diterima',
              errorText: _error,
            ),
            onChanged: (_) => setState(() => _error = null),
            // Fokus tetap di sini jika uangnya belum benar.
            onEditingComplete: () {},
            onSubmitted: _submitPaid,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => setState(() => _paid.text = '$total'),
            child: const Text('Uang pas'),
          ),
          Text(change >= 0
              ? 'Kembalian ${rupiah(change)}'
              : 'Kurang ${rupiah(-change)}'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _busy || change < 0 ? null : _save,
          child: const Text('Simpan (F8)'),
        ),
      ],
    );
    return F8Shortcut(
      onPressed: () {
        if (change >= 0) _save();
      },
      child: dialog,
    );
  }
}
