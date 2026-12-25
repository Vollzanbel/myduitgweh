import 'about_text.dart';

/// Konstanta versi dan konfigurasi format cadangan (backup) MyDuitGweh.
///
/// ATURAN PEMELIHARAAN (PROJECT.md):
/// Setiap kali struktur data berubah (menambah, menghapus, atau mengganti kolom),
/// [currentBackupVersion] wajib dinaikkan (+1) dan BackupParser harus tetap bisa
/// membaca berkas dari semua versi sebelumnya.
class BackupConstants {
  BackupConstants._();

  /// Versi format berkas cadangan saat ini (angka bulat positif, mulai 1)
  static const int currentBackupVersion = 3;

  /// Versi aplikasi saat ini
  static const String currentAppVersion = AboutText.appVersion;

  /// Identitas nama aplikasi yang wajib ada di setiap berkas cadangan
  static const String appIdentifier = 'MyDuitGweh';

  /// Pesan kesalahan standar
  static const String errInvalidBackup =
      'Berkas bukan cadangan MyDuitGweh yang valid.';

  static const String errDamagedDatabase =
      'Salinan database ini rusak dan tidak bisa dibaca.';

  static const String errNewerVersion =
      'Cadangan ini dibuat dengan versi aplikasi yang lebih baru. Perbarui aplikasi dulu.';
}
