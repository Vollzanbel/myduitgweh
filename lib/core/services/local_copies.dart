import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import '../../data/database/app_database.dart';

enum LocalCopyKind {
  daily('harian', 'Salinan harian', keep: 7),
  beforeRestore('sebelum_pulihkan', 'Sebelum Pulihkan Data', keep: 3),
  beforeWipe('sebelum_hapus', 'Sebelum riwayat dihapus', keep: 3),
  beforeUpgrade('sebelum_pembaruan', 'Sebelum aplikasi diperbarui'),
  damaged('bermasalah', 'Data yang tidak bisa dibuka');

  const LocalCopyKind(this.prefix, this.label, {this.keep});

  final String prefix;
  final String label;

  /// Jumlah salinan terbaru yang disimpan. Null berarti tidak pernah dihapus.
  final int? keep;
}

class LocalCopy {
  final File file;
  final LocalCopyKind kind;
  final DateTime savedAt;

  const LocalCopy(this.file, this.kind, this.savedAt);
}

/// Salinan data di penyimpanan internal aplikasi, untuk memulihkan data jika
/// ada yang salah. Salinan ini ikut hilang saat aplikasi dicopot.
class LocalCopies {
  /// [documentsFolder] adalah folder yang juga menyimpan database.
  LocalCopies(this._documentsFolder);

  final Future<Directory> Function() _documentsFolder;

  Future<Directory> _folder() async => Directory(
      p.join((await _documentsFolder()).path, AppDatabase.copiesFolder));

  Future<File> databaseFile() async =>
      File(p.join((await _documentsFolder()).path, AppDatabase.fileName));

  static String _timestamp() =>
      DateFormat('yyyy-MM-dd_HHmmss').format(DateTime.now());

  Future<void> save(LocalCopyKind kind, String json) async {
    final name = kind == LocalCopyKind.daily
        ? DateFormat('yyyy-MM-dd').format(DateTime.now())
        : _timestamp();
    final folder = await (await _folder()).create(recursive: true);
    final target = p.join(folder.path, '${kind.prefix}_$name.json');
    // Berkas lama baru diganti setelah salinan barunya tertulis lengkap
    final temp = File('$target.tmp');
    await temp.writeAsString(json, flush: true);
    await temp.rename(target);

    final keep = kind.keep;
    if (keep != null) {
      final sameKind = (await list()).where((c) => c.kind == kind);
      for (final old in sameKind.skip(keep)) {
        await old.file.delete();
      }
    }
  }

  /// Semua salinan, dari yang terbaru.
  Future<List<LocalCopy>> list() async {
    final folder = await _folder();
    if (!await folder.exists()) return const [];

    final copies = <LocalCopy>[];
    await for (final entry in folder.list()) {
      if (entry is! File) continue;
      if (!const ['.json', '.sqlite'].contains(p.extension(entry.path))) {
        continue;
      }
      for (final kind in LocalCopyKind.values) {
        if (p.basename(entry.path).startsWith('${kind.prefix}_')) {
          copies.add(LocalCopy(entry, kind, await entry.lastModified()));
        }
      }
    }
    return copies..sort((a, b) => b.savedAt.compareTo(a.savedAt));
  }

  /// Memindahkan database yang tidak bisa dibuka ke folder salinan, supaya
  /// aplikasi bisa membuat yang baru tanpa menghapus yang lama.
  Future<void> setDatabaseAside() async {
    final database = await databaseFile();
    final folder = await (await _folder()).create(recursive: true);
    final target = p.join(
        folder.path, '${LocalCopyKind.damaged.prefix}_${_timestamp()}.sqlite');
    // Berkas pendamping harus ikut pindah agar tidak terbaca oleh database baru
    for (final suffix in ['', '-journal', '-wal', '-shm']) {
      final file = File('${database.path}$suffix');
      if (await file.exists()) await file.rename('$target$suffix');
    }
  }

  Future<void> deleteAll() async {
    final folder = await _folder();
    if (await folder.exists()) await folder.delete(recursive: true);
  }
}
