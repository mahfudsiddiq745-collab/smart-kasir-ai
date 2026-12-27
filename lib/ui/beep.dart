import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

final _player = AudioPlayer();

/// Nada tinggi jika barang masuk keranjang, nada rendah jika gagal.
Future<void> beep({required bool success}) async {
  try {
    await _player.stop();
    await _player
        .play(AssetSource(success ? 'beep.wav' : 'beep_error.wav'));
  } catch (e) {
    // Bunyi hanya tanda tambahan; transaksi tidak boleh terganggu.
    debugPrint('Bunyi gagal diputar: $e');
  }
}
