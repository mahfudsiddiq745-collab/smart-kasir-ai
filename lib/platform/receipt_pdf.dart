import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../domain/printing.dart';

/// Huruf PDF bawaan hanya mendukung Latin-1.
String _latin(String text) =>
    String.fromCharCodes([for (final r in text.runes) r < 256 ? r : 63]);

({PdfPageFormat format, double fontSize}) receiptFormat(
    int lineCount, PaperSize size) {
  const margin = 4 * PdfPageFormat.mm;
  final width = (size == PaperSize.mm58 ? 58 : 80) * PdfPageFormat.mm;
  // Lebar satu huruf Courier = 0,6 x ukuran huruf.
  final fontSize = (width - margin * 2) / (size.columns * 0.6);
  final height = (lineCount + 4) * fontSize * 1.25 + margin * 2;
  return (
    format: PdfPageFormat(width, height, marginAll: margin),
    fontSize: fontSize,
  );
}

Future<Uint8List> buildReceiptPdf(List<String> lines, PaperSize size) {
  final layout = receiptFormat(lines.length, size);
  final style = pw.TextStyle(font: pw.Font.courier(), fontSize: layout.fontSize);
  final document = pw.Document()
    ..addPage(pw.Page(
      pageFormat: layout.format,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          for (final line in lines) pw.Text(_latin(line), style: style),
        ],
      ),
    ));
  return document.save();
}

/// Membuka dialog cetak sistem atau browser.
Future<void> printWithDialog(List<String> lines, PaperSize size) async {
  final bytes = await buildReceiptPdf(lines, size);
  await Printing.layoutPdf(
    name: 'struk',
    format: receiptFormat(lines.length, size).format,
    onLayout: (_) async => bytes,
  );
}
