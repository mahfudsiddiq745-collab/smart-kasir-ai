import '../domain/printing.dart';

/// Android: tempat driver Bluetooth/USB thermal (tahap berikutnya).
class _AndroidPrinter implements PrinterService {
  @override
  bool get canPrint => false;

  @override
  String get description =>
      'Android: printer Bluetooth/USB thermal belum diaktifkan.';

  @override
  Future<void> printLines(List<String> lines) =>
      throw UnsupportedError(description);
}

PrinterService createPrinter() => _AndroidPrinter();
