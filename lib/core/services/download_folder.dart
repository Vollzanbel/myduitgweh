import 'package:flutter/services.dart';

/// Folder Download/MyDuitGweh di ponsel. Isinya tetap ada walaupun aplikasi
/// dicopot. Dikerjakan oleh DownloadCopies.kt, yang menyimpan 7 hari terakhir.
class DownloadFolder {
  const DownloadFolder();

  static const String displayName = 'Download/MyDuitGweh';
  static const _channel = MethodChannel('myduitgweh/unduhan');

  /// Hanya Android 10 ke atas yang mengizinkannya tanpa izin tambahan.
  Future<bool> get isSupported async {
    try {
      return await _channel.invokeMethod<bool>('didukung') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Menyimpan salinan hari [day], menggantikan salinan hari yang sama.
  /// Melempar [PlatformException] jika ponsel menolak.
  Future<void> save({
    required String day,
    required String time,
    required String json,
  }) {
    return _channel.invokeMethod<void>('simpan', {
      'hari': day,
      'jam': time,
      'isi': json,
    });
  }
}
