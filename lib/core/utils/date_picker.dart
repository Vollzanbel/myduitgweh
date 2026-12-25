import 'package:flutter/material.dart';

/// Menampilkan kalender yang rentangnya selalu memuat [initialDate].
///
/// Kalender bawaan gagal terbuka jika tanggal awalnya di luar rentang, misalnya
/// tenggat target yang sudah lewat.
Future<DateTime?> pickDate(
  BuildContext context, {
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
}) {
  return showDatePicker(
    context: context,
    initialDate: initialDate,
    firstDate: initialDate.isBefore(firstDate) ? initialDate : firstDate,
    lastDate: initialDate.isAfter(lastDate) ? initialDate : lastDate,
    helpText: helpText,
    cancelText: 'Batal',
    confirmText: 'Pilih',
  );
}
