/// Penulis file Excel (.xlsx) sederhana: teks dan angka saja.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

class XlsxSheet {
  XlsxSheet(this.name, this.rows);

  /// Maksimal 31 karakter, tanpa : \ / ? * [ ]
  final String name;

  /// Baris pertama adalah judul kolom.
  final List<List<Object?>> rows;
}

String _escape(String text) => text
    .replaceAll(RegExp('[\u0000-\u0008\u000B\u000C\u000E-\u001F]'), '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _column(int index) {
  var n = index + 1;
  var name = '';
  while (n > 0) {
    n--;
    name = String.fromCharCode(65 + n % 26) + name;
    n ~/= 26;
  }
  return name;
}

String _sheetXml(XlsxSheet sheet) {
  final out = StringBuffer(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<cols><col min="1" max="20" width="20" customWidth="1"/></cols>'
      '<sheetData>');
  for (var r = 0; r < sheet.rows.length; r++) {
    out.write('<row r="${r + 1}">');
    for (var c = 0; c < sheet.rows[r].length; c++) {
      final value = sheet.rows[r][c];
      final ref = '${_column(c)}${r + 1}';
      if (value is num) {
        out.write('<c r="$ref"><v>$value</v></c>');
      } else {
        // Teks "inline" tidak pernah dijalankan sebagai rumus.
        out.write('<c r="$ref" t="inlineStr"><is><t xml:space="preserve">'
            '${_escape('${value ?? ''}')}</t></is></c>');
      }
    }
    out.write('</row>');
  }
  out.write('</sheetData></worksheet>');
  return out.toString();
}

Uint8List buildXlsx(List<XlsxSheet> sheets) {
  const head = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  const rel =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const type = 'application/vnd.openxmlformats-officedocument.spreadsheetml';
  final files = <String, String>{
    '[Content_Types].xml': '$head'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="$type.sheet.main+xml"/>'
        '${[
      for (var i = 1; i <= sheets.length; i++)
        '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="$type.worksheet+xml"/>'
    ].join()}'
        '</Types>',
    '_rels/.rels': '$head'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="$rel/officeDocument" Target="xl/workbook.xml"/>'
        '</Relationships>',
    'xl/workbook.xml': '$head'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="$rel">'
        '<sheets>${[
      for (var i = 0; i < sheets.length; i++)
        '<sheet name="${_escape(sheets[i].name)}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'
    ].join()}</sheets></workbook>',
    'xl/_rels/workbook.xml.rels': '$head'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '${[
      for (var i = 1; i <= sheets.length; i++)
        '<Relationship Id="rId$i" Type="$rel/worksheet" Target="worksheets/sheet$i.xml"/>'
    ].join()}'
        '</Relationships>',
    for (var i = 0; i < sheets.length; i++)
      'xl/worksheets/sheet${i + 1}.xml': _sheetXml(sheets[i]),
  };
  final archive = Archive();
  files.forEach((name, content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  });
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
