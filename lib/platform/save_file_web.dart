import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Web: mengunduh file lewat browser.
Future<void> saveFile(Uint8List bytes, String fileName, String mimeType) async {
  final blob = web.Blob(
      <JSAny>[bytes.toJS].toJS, web.BlobPropertyBag(type: mimeType));
  final url = web.URL.createObjectURL(blob);
  web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..click();
  Future<void>.delayed(
      const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
}
