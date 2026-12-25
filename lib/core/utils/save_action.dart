import 'package:flutter/material.dart';

/// Penyimpanan yang dijalankan sebuah tombol.
///
/// Ketukan berikutnya diabaikan sampai penyimpanan selesai, supaya ketukan
/// ganda tidak mencatat dua kali. Jika gagal, pengguna diberi tahu.
class SaveAction {
  bool _isRunning = false;

  /// Mengembalikan true jika [save] selesai tanpa kendala.
  Future<bool> run(BuildContext context, Future<void> Function() save) async {
    if (_isRunning) return false;
    _isRunning = true;
    try {
      await save();
      return true;
    } catch (e, stack) {
      debugPrint('Gagal menyimpan: $e\n$stack');
    } finally {
      _isRunning = false;
    }

    if (context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Belum Berhasil'),
          content: const Text(
            'Terjadi kendala, jadi tidak ada data yang berubah. Silakan coba '
            'lagi. Kalau tetap gagal, pastikan penyimpanan HP tidak penuh.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    }
    return false;
  }
}
