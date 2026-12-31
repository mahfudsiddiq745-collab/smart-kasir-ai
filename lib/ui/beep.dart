import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

final _player = AudioPlayer();

/// Dimatikan saat tes, karena tidak ada perangkat suara.
@visibleForTesting
bool beepEnabled = true;

/// Nada tinggi jika barang masuk keranjang, nada rendah jika gagal.
Future<void> beep({required bool success}) async {
  if (!beepEnabled) return;
  try {
    await _player.stop();
    await _player
        .play(AssetSource(success ? 'beep.wav' : 'beep_error.wav'));
  } catch (e) {
    // Bunyi hanya tanda tambahan; transaksi tidak boleh terganggu.
    debugPrint('Bunyi gagal diputar: $e');
  }
}
