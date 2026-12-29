import '../domain/printing.dart';
import 'receipt_pdf.dart';

/// Web: cetak lewat dialog browser ke printer yang terpasang di komputer.
class _WebPrinter implements PrinterService {
  @override
  String get description =>
      'Cetak lewat dialog browser (printer USB/jaringan di komputer).';

  @override
  bool get supportsBluetooth => false;

  @override
  Future<List<PrinterDevice>> devices() async => const [];

  @override
  Future<void> printLines(List<String> lines, PaperSize size,
          {String? bluetoothAddress}) =>
      printWithDialog(lines, size);
}

PrinterService createPrinter() => _WebPrinter();
