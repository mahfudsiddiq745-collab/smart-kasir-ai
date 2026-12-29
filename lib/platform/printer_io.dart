import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../domain/escpos.dart';
import '../domain/printing.dart';
import 'receipt_pdf.dart';

/// Android: Bluetooth thermal langsung, atau dialog cetak Android.
class _AndroidPrinter implements PrinterService {
  @override
  String get description =>
      'Printer Bluetooth thermal atau dialog cetak Android.';

  @override
  bool get supportsBluetooth => true;

  Future<void> _ready() async {
    final granted = await [
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
    ].request();
    if (granted.values.any((s) => !s.isGranted)) {
      throw PrinterException(
          'Izinkan akses "Perangkat di sekitar" untuk aplikasi ini.');
    }
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      throw PrinterException('Nyalakan Bluetooth lebih dulu.');
    }
  }

  @override
  Future<List<PrinterDevice>> devices() async {
    await _ready();
    final paired = await PrintBluetoothThermal.pairedBluetooths;
    return [for (final d in paired) PrinterDevice(d.name, d.macAdress)];
  }

  @override
  Future<void> printLines(List<String> lines, PaperSize size,
      {String? bluetoothAddress}) async {
    if (bluetoothAddress == null || bluetoothAddress.isEmpty) {
      return printWithDialog(lines, size);
    }
    await _ready();
    if (!await PrintBluetoothThermal.connectionStatus &&
        !await PrintBluetoothThermal.connect(
            macPrinterAddress: bluetoothAddress)) {
      throw PrinterException(
          'Tidak dapat terhubung. Pastikan printer menyala dan dekat.');
    }
    final sent = await PrintBluetoothThermal.writeBytes(escPosBytes(lines));
    // Sambungan ditutup agar printer bisa dipakai perangkat lain.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await PrintBluetoothThermal.disconnect;
    if (!sent) throw PrinterException('Gagal mengirim data ke printer.');
  }
}

PrinterService createPrinter() => _AndroidPrinter();
