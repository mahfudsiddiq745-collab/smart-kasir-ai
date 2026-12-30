import 'package:flutter_test/flutter_test.dart';
import 'package:smart_kasir_ai/core/format.dart';
import 'package:smart_kasir_ai/domain/cart.dart';
import 'package:smart_kasir_ai/domain/models.dart';
import 'package:smart_kasir_ai/domain/printing.dart';
import 'package:smart_kasir_ai/ui/menu.dart';

void main() {
  const product = Product(
      id: 'p1', name: 'Pulpen', category: 'ATK', price: 3000, cost: 2000, stock: 2);

  test('mencari barang lewat barcode', () {
    final item = product.copyWith(barcode: '8991234567890');
    expect(findByBarcode([item], ' 8991234567890 ')?.id, 'p1');
    expect(findByBarcode([item], '123'), isNull);
    expect(findByBarcode([product], ''), isNull);
    expect(Product.fromMap(item.toMap()).barcode, '8991234567890');
    // Data lama tanpa kolom barcode tetap terbaca.
    expect(Product.fromMap(product.toMap()..remove('barcode')).barcode, '');
  });

  test('persentase margin', () {
    final m = hitungMargin(3000, 2000);
    expect(m.profit, 1000);
    expect(persen(m.ofCost!), '50%');
    expect(persen(m.ofPrice!), '33,3%');
    expect(hitungMargin(1500, 2000).profit, -500);
    expect(hitungMargin(1000, 0).ofCost, isNull);
    expect(hitungMargin(0, 500).ofPrice, isNull);
  });

  test('kode otomatis unik dan berupa angka', () {
    final now = DateTime(2026, 1, 1);
    final first = makeBarcode(const [], now);
    expect(RegExp(r'^20\d{11}$').hasMatch(first), isTrue);
    expect(makeBarcode([product.copyWith(barcode: first)], now),
        isNot(first));
  });

  test('format Rupiah', () {
    expect(rupiah(0), 'Rp0');
    expect(rupiah(1500000), 'Rp1.500.000');
    expect(rupiah(-2500), '-Rp2.500');
    expect(parseRupiah('Rp 10.000'), 10000);
  });

  test('keranjang tidak boleh melebihi stok', () {
    final cart = Cart();
    expect(cart.add(product), isTrue);
    expect(cart.add(product), isTrue);
    expect(cart.add(product), isFalse);
    expect(cart.total, 6000);
  });

  test('struk 58 mm dan 80 mm tidak melebihi lebar kertas', () {
    final sale = Sale(
      id: '12345678-aaaa',
      createdAt: DateTime(2026, 1, 2, 3, 4),
      cashierId: 'k',
      items: const [
        SaleItem(
            productId: 'p1',
            name: 'Nama barang yang sangat panjang sekali untuk satu baris struk',
            price: 3000,
            cost: 2000,
            qty: 2),
      ],
      paid: 10000,
    );
    for (final size in PaperSize.values) {
      final lines = buildReceipt(sale, 'Toko Uji', size);
      expect(lines.every((l) => l.length <= size.columns), isTrue);
      expect(lines.join('\n'), contains('Rp4.000'));
    }
  });

  test('kasir tidak melihat menu khusus pemilik', () {
    const kasir = AppUser(id: 'k', name: 'K', role: UserRole.kasir);
    const pemilik = AppUser(id: 'o', name: 'O', role: UserRole.pemilik);
    expect(AppMenu.forUser(pemilik).length, 14);
    expect(AppMenu.forUser(kasir), isNot(contains(AppMenu.keuntungan)));
    expect(AppMenu.forUser(kasir), contains(AppMenu.kasir));
  });
}
