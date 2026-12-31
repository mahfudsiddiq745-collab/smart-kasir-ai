import 'package:flutter/material.dart';

import '../app/controller.dart';
import '../domain/models.dart';
import '../domain/printing.dart';
import 'f8_shortcut.dart';

class ReceiptDialog extends StatefulWidget {
  const ReceiptDialog({
    super.key,
    required this.controller,
    required this.sale,
    required this.title,
    required this.closeLabel,
  });

  final AppController controller;
  final Sale sale;
  final String title;
  final String closeLabel;

  @override
  State<ReceiptDialog> createState() => _ReceiptDialogState();
}

class _ReceiptDialogState extends State<ReceiptDialog> {
  late PaperSize _size = widget.controller.paperSize;
  bool _printing = false;
  String? _error;

  Future<void> _print() async {
    if (_printing) return;
    setState(() {
      _printing = true;
      _error = null;
    });
    try {
      await widget.controller.printReceipt(widget.sale, _size);
    } catch (e) {
      if (mounted) setState(() => _error = 'Gagal mencetak: $e');
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lines =
        buildReceipt(widget.sale, widget.controller.storeName, _size);
    final dialog = AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          children: [
            SegmentedButton<PaperSize>(
              segments: const [
                ButtonSegment(value: PaperSize.mm58, label: Text('58 mm')),
                ButtonSegment(value: PaperSize.mm80, label: Text('80 mm')),
              ],
              selected: {_size},
              onSelectionChanged: (s) => setState(() => _size = s.first),
            ),
            const SizedBox(height: 12),
            FittedBox(
              child: Text(lines.join('\n'),
                  style: const TextStyle(fontFamily: 'monospace')),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
      actions: [
        OutlinedButton.icon(
          onPressed: _printing ? null : _print,
          icon: const Icon(Icons.print),
          label: Text(_printing ? 'Mencetak...' : 'Cetak struk'),
        ),
        FilledButton(
          // Enter langsung memulai transaksi baru.
          autofocus: true,
          onPressed: () => Navigator.pop(context),
          child: Text(widget.closeLabel),
        ),
      ],
    );
    return F8Shortcut(
      onPressed: () => Navigator.pop(context),
      child: dialog,
    );
  }
}
