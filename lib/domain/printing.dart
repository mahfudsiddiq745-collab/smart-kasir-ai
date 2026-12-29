import '../core/format.dart';
import 'models.dart';

enum PaperSize {
  mm58(32),
  mm80(48);

  const PaperSize(this.columns);
  final int columns;
}

class PrinterDevice {
  const PrinterDevice(this.name, this.address);
  final String name;
  final String address;
}

class PrinterException implements Exception {
  PrinterException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Kontrak printer. Implementasi Android dan Web terpisah.
abstract class PrinterService {
  String get description;
  bool get supportsBluetooth;

  /// Printer Bluetooth yang sudah dipasangkan (Android).
  Future<List<PrinterDevice>> devices();

  /// Tanpa [bluetoothAddress], memakai dialog cetak sistem/browser.
  Future<void> printLines(List<String> lines, PaperSize size,
      {String? bluetoothAddress});
}

List<String> buildReceipt(Sale sale, String storeName, PaperSize size) {
  final width = size.columns;
  final line = '-' * width;

  String center(String text) {
    final t = text.length > width ? text.substring(0, width) : text;
    return '${' ' * ((width - t.length) ~/ 2)}$t';
  }

  List<String> row(String left, String right) {
    final gap = width - left.length - right.length;
    if (gap >= 1) return ['$left${' ' * gap}$right'];
    return [left, right.padLeft(width)];
  }

  List<String> wrap(String text) => [
        for (var i = 0; i < text.length; i += width)
          text.substring(i, i + width > text.length ? text.length : i + width),
      ];

  return [
    center(storeName),
    center(tanggalJam(sale.createdAt)),
    center('No: ${sale.id.substring(0, 8).toUpperCase()}'),
    if (sale.customerName.isNotEmpty)
      ...wrap('Pelanggan: ${sale.customerName}'),
    line,
    for (final item in sale.items) ...[
      ...wrap(item.name),
      ...row('  ${item.qty} x ${rupiah(item.price)}', rupiah(item.subtotal)),
    ],
    line,
    ...row('TOTAL', rupiah(sale.total)),
    ...row('TUNAI', rupiah(sale.paid)),
    ...row('KEMBALI', rupiah(sale.change)),
    line,
    center('Terima kasih'),
  ];
}
