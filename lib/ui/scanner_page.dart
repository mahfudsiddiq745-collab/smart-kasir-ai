import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Scan lewat kamera.
/// Tanpa [onCode]: menutup halaman dan mengembalikan satu kode.
/// Dengan [onCode]: terus memindai dan menampilkan hasil tiap barang.
class ScannerPage extends StatefulWidget {
  const ScannerPage({super.key, this.onCode, this.stopOn});

  final String Function(String code)? onCode;

  /// Saat memindai terus: kode yang menutup halaman dan dikembalikan.
  final bool Function(String code)? stopOn;

  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> {
  String? _lastCode;
  DateTime _lastSeen = DateTime.fromMillisecondsSinceEpoch(0);
  String _result = 'Arahkan kamera ke barcode';
  bool _done = false;

  void _detected(BarcodeCapture capture) {
    if (_done || capture.barcodes.isEmpty) return;
    final code = capture.barcodes.first.rawValue?.trim();
    if (code == null || code.isEmpty) return;

    final now = DateTime.now();
    // Barcode yang masih terlihat tidak dihitung dua kali.
    final stillVisible = code == _lastCode &&
        now.difference(_lastSeen) < const Duration(milliseconds: 1500);
    _lastCode = code;
    _lastSeen = now;
    if (stillVisible) return;

    if (widget.onCode == null || (widget.stopOn?.call(code) ?? false)) {
      _done = true;
      Navigator.pop(context, code);
      return;
    }
    setState(() => _result = widget.onCode!(code));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan barcode')),
      body: Column(
        children: [
          Expanded(
            child: MobileScanner(
              onDetect: _detected,
              errorBuilder: (context, error) => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Kamera tidak dapat dibuka. Izinkan akses kamera, '
                    'atau ketik kode secara manual.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(_result, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Selesai'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
