import 'package:flutter/services.dart';

/// Menahan ketikan yang membuat nama melebihi batas kolom database.
///
/// Database menghitung satu emoji sebagai beberapa huruf, jadi batas bawaan
/// Flutter yang menghitung per karakter tidak bisa dipakai.
class NameLengthFormatter extends TextInputFormatter {
  static const int category = 50;
  static const int goal = 100;

  final int maxLength;

  NameLengthFormatter(this.maxLength);

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) =>
      newValue.text.length <= maxLength ? newValue : oldValue;
}
