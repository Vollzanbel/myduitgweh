import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

/// Cadangan yang dikirim ke aplikasi ini lewat menu Bagikan aplikasi lain,
/// termasuk dari MyDuitGweh versi lama. TerimaCadanganActivity.kt menaruh
/// berkasnya di folder sementara sebelum membuka aplikasi.
class IncomingBackup {
  IncomingBackup(this._temporaryFolder);

  static const String fileName = 'cadangan_masuk';

  final Future<Directory> Function() _temporaryFolder;

  Future<File> _file() async =>
      File(p.join((await _temporaryFolder()).path, fileName));

  Future<bool> isWaiting() async {
    try {
      return await (await _file()).exists();
    } catch (_) {
      // Tanpa folder sementara berarti tidak ada kiriman
      return false;
    }
  }

  /// Mengambil kiriman dan menghapusnya dari folder sementara, sehingga tidak
  /// ditawarkan dua kali.
  Future<Uint8List> take() async {
    final file = await _file();
    try {
      return await file.readAsBytes();
    } finally {
      await file.delete();
    }
  }
}
