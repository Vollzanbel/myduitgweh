import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../data/database/app_database.dart';
import '../../data/models/finance_data.dart';
import '../constants/backup_constants.dart';
import 'backup_parser.dart';
import 'local_copies.dart';
import 'preferences_service.dart';

/// Isi satu berkas cadangan. [fingerprint] hanya berubah jika datanya berubah.
typedef Backup = ({String json, String fingerprint, bool isEmpty});

/// Mencadangkan dan memulihkan seluruh data aplikasi.
class BackupService {
  BackupService({
    required AppDatabase db,
    required PreferencesService prefs,
    required LocalCopies copies,
  })  : _db = db,
        _prefs = prefs,
        _copies = copies;

  final AppDatabase _db;
  final PreferencesService _prefs;
  final LocalCopies _copies;

  static const _mimeType = 'application/json';

  Future<Backup> createBackup() async {
    final data = await _db.readAll();
    final header = <String, dynamic>{
      'appName': BackupConstants.appIdentifier,
      'backupVersion': BackupConstants.currentBackupVersion,
      'appVersion': BackupConstants.currentAppVersion,
      'createdAt': DateTime.now().toIso8601String(),
      'preferences': {
        'userName': _prefs.userName,
        'themeMode': _prefs.themeMode,
        'activeDuitKey': _prefs.activeDuitKey,
        'isBalanceHidden': _prefs.isBalanceHidden,
        'historyFilter': _prefs.historyFilter,
        'hideBalance': _prefs.getAllDuitHideBalance(),
      },
    };
    return _offMainThread(
      data.transactions.length > 2000,
      () => _encode(header, data),
    );
  }

  static Backup _encode(Map<String, dynamic> header, FinanceData data) {
    final content = <String, dynamic>{
      'wallets': [for (final w in data.wallets) w.toMap()],
      'categories': [for (final c in data.categories) c.toMap()],
      'transactions': [for (final t in data.transactions) t.toMap()],
      'savingGoals': [for (final g in data.goals) g.toMap()],
    };
    return (
      json: const JsonEncoder.withIndent('  ').convert({...header, ...content}),
      fingerprint: sha256.convert(utf8.encode(jsonEncode(content))).toString(),
      isEmpty: data.isEmpty,
    );
  }

  /// Pekerjaan berat dipindah ke isolate lain agar layar tidak membeku.
  static Future<T> _offMainThread<T>(bool isHeavy, T Function() work) async {
    return isHeavy ? await Isolate.run(work) : work();
  }

  static String _newFileName() {
    final time = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    return 'MyDuitGweh_Backup_$time.json';
  }

  /// Menyimpan cadangan ke folder yang dipilih pengguna.
  /// Mengembalikan false jika pengguna membatalkan.
  Future<bool> saveToPhone() async {
    final backup = await createBackup();
    final savedTo = await FilePicker.saveFile(
      dialogTitle: 'Simpan Cadangan MyDuitGweh',
      fileName: _newFileName(),
      bytes: utf8.encode(backup.json),
      mimeType: _mimeType,
    );
    if (savedTo == null) return false;
    await _prefs.setLastBackupAt(DateTime.now());
    return true;
  }

  /// Mengirim cadangan ke aplikasi lain, misalnya Drive atau WhatsApp.
  /// Mengembalikan false jika pengguna membatalkan.
  Future<bool> share() async {
    final backup = await createBackup();
    final shared = await _shareFile(
      utf8.encode(backup.json),
      _newFileName(),
      _mimeType,
    );
    if (shared) await _prefs.setLastBackupAt(DateTime.now());
    return shared;
  }

  /// Membagikan berkas salinan atau database apa adanya.
  static Future<bool> shareRawFile(File file) async => _shareFile(
        await file.readAsBytes(),
        p.basename(file.path),
        p.extension(file.path) == '.json'
            ? _mimeType
            : 'application/octet-stream',
      );

  static Future<bool> _shareFile(
    Uint8List bytes,
    String name,
    String mimeType,
  ) async {
    final folder = await Directory.systemTemp.createTemp('bagikan');
    try {
      final file = File(p.join(folder.path, name));
      await file.writeAsBytes(bytes, flush: true);
      final result = await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: mimeType, name: name)],
        subject: 'Cadangan Data MyDuitGweh',
      ));
      return result.status == ShareResultStatus.success;
    } finally {
      await folder.delete(recursive: true);
    }
  }

  /// Meminta pengguna memilih berkas cadangan, lalu membacanya.
  /// Mengembalikan null jika pengguna membatalkan.
  static Future<BackupContents?> pick() async {
    // Tidak dibatasi ke .json karena sebagian aplikasi menyimpan berkas dengan
    // jenis lain, sehingga cadangan yang sah tidak bisa dipilih
    final file = await FilePicker.pickFile();
    return file == null ? null : read(await file.readAsBytes());
  }

  /// Membaca berkas cadangan (.json) atau salinan database (.sqlite) tanpa
  /// mengubah data aplikasi. Melempar [BackupException] jika tidak bisa dibaca.
  static Future<BackupContents> read(Uint8List bytes) async {
    const sqliteHeader = 'SQLite format 3';
    const sqliteHeaderSize = 100;
    if (bytes.length >= sqliteHeaderSize &&
        String.fromCharCodes(bytes.take(sqliteHeader.length)) == sqliteHeader) {
      return _readDatabase(bytes);
    }
    return _offMainThread(
      bytes.length > 500000,
      () => BackupParser.parse(utf8.decode(bytes, allowMalformed: true)),
    );
  }

  static Future<BackupContents> _readDatabase(Uint8List bytes) async {
    // Nomor versi struktur data tersimpan di kepala berkas SQLite
    final version = ByteData.sublistView(bytes).getUint32(60);
    if (version > AppDatabase.latestSchemaVersion) {
      throw const BackupException(BackupConstants.errNewerVersion);
    }
    final folder = await Directory.systemTemp.createTemp('impor');
    final file = File(p.join(folder.path, AppDatabase.fileName));
    await file.writeAsBytes(bytes, flush: true);
    final db = AppDatabase.fromFile(file, copiesPath: folder.path);
    try {
      return BackupContents(data: await db.readAll());
    } catch (_) {
      throw const BackupException(BackupConstants.errDamagedDatabase);
    } finally {
      try {
        await db.close();
        await folder.delete(recursive: true);
      } catch (_) {
        // Berkas sementara boleh tertinggal, sistem membersihkannya sendiri
      }
    }
  }

  /// Menyalin data saat ini ke penyimpanan internal sebelum diganti atau
  /// dihapus. Data kosong tidak disalin.
  Future<void> saveSafetyCopy(LocalCopyKind kind) async {
    final current = await createBackup();
    if (!current.isEmpty) await _copies.save(kind, current.json);
  }

  /// Mengganti seluruh data dengan isi cadangan.
  ///
  /// Data saat ini disalin dulu, lalu diganti dalam satu transaksi: jika ada
  /// yang gagal, data saat ini tidak berubah dan [BackupException] dilempar.
  Future<void> restore(BackupContents contents) async {
    try {
      await saveSafetyCopy(LocalCopyKind.beforeRestore);
      await _db.replaceAll(contents.data);
    } catch (e) {
      throw BackupException(
        'Data gagal dipulihkan dan data Anda saat ini tidak berubah.\n\n$e',
      );
    }
    await _restorePreferences(contents.preferences);
  }

  Future<void> _restorePreferences(Map<String, dynamic> saved) async {
    if (saved['userName'] case final String name when name.trim().isNotEmpty) {
      await _prefs.setUserName(name.trim());
    }
    if (saved['themeMode'] case final String mode) {
      await _prefs.setThemeMode(mode);
    }
    if (saved['activeDuitKey'] case final String key) {
      await _prefs.setActiveDuitKey(key);
    }
    if (saved['historyFilter'] case final String filter) {
      await _prefs.setHistoryFilter(filter);
    }
    if (saved['isBalanceHidden'] case final bool hidden) {
      await _prefs.setIsBalanceHidden(hidden);
    }
    if (saved['hideBalance'] case final Map<String, dynamic> perDuit) {
      for (final MapEntry(:key, :value) in perDuit.entries) {
        if (value is bool) await _prefs.setHideBalanceForDuit(key, value);
      }
    }
  }
}
