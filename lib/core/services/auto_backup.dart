import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import 'backup_service.dart';
import 'download_folder.dart';
import 'local_copies.dart';
import 'preferences_service.dart';

/// Menyalin data secara berkala tanpa perlu diingat pengguna: selalu ke
/// penyimpanan internal, dan ke folder Download jika diaktifkan.
class AutoBackup {
  AutoBackup({
    required BackupService backup,
    required LocalCopies copies,
    required PreferencesService prefs,
    DownloadFolder downloads = const DownloadFolder(),
  })  : _backup = backup,
        _copies = copies,
        _prefs = prefs,
        _downloads = downloads;

  final BackupService _backup;
  final LocalCopies _copies;
  final PreferencesService _prefs;
  final DownloadFolder _downloads;
  Future<void>? _running;

  /// Dipanggil saat aplikasi dibuka dan ditinggalkan. Hanya menulis jika
  /// datanya berubah, dan kegagalannya tidak pernah mengganggu aplikasi.
  Future<void> run() =>
      _running ??= _copyIfChanged().whenComplete(() => _running = null);

  Future<void> _copyIfChanged() async {
    try {
      final backup = await _backup.createBackup();
      // Data kosong tidak boleh menggeser salinan yang masih berisi
      if (backup.isEmpty) return;

      if (backup.fingerprint != _prefs.localCopyFingerprint) {
        await _copies.save(LocalCopyKind.daily, backup.json);
        await _prefs.setLocalCopyFingerprint(backup.fingerprint);
      }
      if (_prefs.isDownloadCopyEnabled &&
          backup.fingerprint != _prefs.downloadCopyFingerprint) {
        await _saveToDownloads(backup);
      }
    } catch (e) {
      debugPrint('[AutoBackup] $e');
    }
  }

  /// Mengaktifkan salinan ke folder Download sekaligus membuat yang pertama.
  /// Melempar error jika ponsel menolak, dan pengaturannya tidak jadi aktif.
  Future<void> enableDownloadCopy() async {
    await _saveToDownloads(await _backup.createBackup());
    await _prefs.setDownloadCopyEnabled(true);
  }

  Future<void> _saveToDownloads(Backup backup) async {
    final now = DateTime.now();
    await _downloads.save(
      day: DateFormat('yyyyMMdd').format(now),
      time: DateFormat('HHmmss').format(now),
      json: backup.json,
    );
    await _prefs.setDownloadCopyFingerprint(backup.fingerprint);
    await _prefs.setLastBackupAt(now);
  }
}
