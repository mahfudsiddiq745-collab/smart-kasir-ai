import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_kasir_ai/domain/escpos.dart';
import 'package:smart_kasir_ai/domain/export.dart';
import 'package:smart_kasir_ai/domain/models.dart';
import 'package:smart_kasir_ai/domain/printing.dart';
import 'package:smart_kasir_ai/domain/xlsx.dart';
import 'package:smart_kasir_ai/platform/receipt_pdf.dart';

void main() {
  test('file Excel berisi semua lembar dan teks aman', () {
    final bytes = buildXlsx(buildExportSheets(
      products: const [
        Product(
            id: 'p',
            name: '=Pulpen <A&B>',
            category: 'ATK',
            price: 3000,
            cost: 2000,
            stock: 4),
      ],
      sales: const [],
      purchases: const [],
      expenses: const [],
      contacts: const [],
    ));
    final zip = ZipDecoder().decodeBytes(bytes);
    String read(String name) =>
        utf8.decode(zip.findFile(name)!.content as List<int>);
    expect(read('xl/workbook.xml'), contains('Detail Penjualan'));
    final sheet = read('xl/worksheets/sheet1.xml');
    expect(sheet, contains('=Pulpen &lt;A&amp;B&gt;'));
    expect(sheet, contains('<c r="E2"><v>3000</v></c>'));
    expect(sheet, isNot(contains('<f>')));
    File('build/contoh.xlsx')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes);
  });

  test('data printer dan struk PDF', () async {
    final data = escPosBytes(['Halo é']);
    expect(data.take(2), [0x1B, 0x40]);
    expect(String.fromCharCodes(data.sublist(2, 8)), 'Halo ?');
    for (final size in PaperSize.values) {
      final pdf = await buildReceiptPdf(['Toko Uji', 'Kopi ☕'], size);
      expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    }
  });
}
