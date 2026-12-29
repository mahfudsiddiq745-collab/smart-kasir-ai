import '../core/format.dart';
import 'models.dart';
import 'records.dart';
import 'xlsx.dart';

/// Menyusun lembar Excel dari data toko.
List<XlsxSheet> buildExportSheets({
  required List<Product> products,
  required List<Sale> sales,
  required List<Purchase> purchases,
  required List<Expense> expenses,
  required List<Contact> contacts,
}) {
  return [
    XlsxSheet('Barang', [
      ['Nama', 'Kategori', 'Barcode', 'Harga Modal', 'Harga Jual', 'Stok'],
      for (final p in products)
        [
          p.name,
          p.category,
          p.barcode,
          p.cost,
          p.price,
          p.tracksStock ? p.stock : 'Jasa',
        ],
    ]),
    XlsxSheet('Penjualan', [
      [
        'No Transaksi',
        'Waktu',
        'Pelanggan',
        'Total',
        'Dibayar',
        'Kembali',
        'Laba Kotor',
        'Status',
      ],
      for (final s in sales)
        [
          s.id,
          tanggalJam(s.createdAt),
          s.customerName,
          s.total,
          s.paid,
          s.change,
          s.profit,
          syncLabel(s.status),
        ],
    ]),
    XlsxSheet('Detail Penjualan', [
      [
        'No Transaksi',
        'Waktu',
        'Barang',
        'Jumlah',
        'Harga Modal',
        'Harga Jual',
        'Subtotal',
      ],
      for (final s in sales)
        for (final i in s.items)
          [
            s.id,
            tanggalJam(s.createdAt),
            i.name,
            i.qty,
            i.cost,
            i.price,
            i.subtotal,
          ],
    ]),
    XlsxSheet('Pembelian', [
      ['Waktu', 'Supplier', 'Barang', 'Jumlah', 'Harga Beli', 'Subtotal'],
      for (final p in purchases)
        for (final i in p.items)
          [
            tanggalJam(p.createdAt),
            p.supplierName,
            i.name,
            i.qty,
            i.cost,
            i.subtotal,
          ],
    ]),
    XlsxSheet('Pengeluaran', [
      ['Waktu', 'Jenis', 'Catatan', 'Jumlah'],
      for (final e in expenses)
        [tanggalJam(e.spentAt), e.category, e.note, e.amount],
    ]),
    XlsxSheet('Kontak', [
      ['Jenis', 'Nama', 'Nomor HP', 'Alamat'],
      for (final c in contacts) [c.kind.name, c.name, c.phone, c.address],
    ]),
  ];
}
