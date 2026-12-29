import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// Android: membuka menu bagikan (simpan ke Drive, Files, WhatsApp, dll).
Future<void> saveFile(Uint8List bytes, String fileName, String mimeType) async {
  await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, mimeType: mimeType)],
    fileNameOverrides: [fileName],
  ));
}
