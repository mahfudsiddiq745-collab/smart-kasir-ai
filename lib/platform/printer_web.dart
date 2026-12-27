import '../domain/printing.dart';

/// Web: tempat pencetakan lewat dialog cetak browser (tahap berikutnya).
class _WebPrinter implements PrinterService {
  @override
  bool get canPrint => false;

  @override
  String get description =>
      'Web: cetak struk lewat browser belum diaktifkan.';

  @override
  Future<void> printLines(List<String> lines) =>
      throw UnsupportedError(description);
}

PrinterService createPrinter() => _WebPrinter();
