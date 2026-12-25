/// Format catatan otomatis pada transaksi setoran dan penutupan target impian.
class GoalDepositNote {
  GoalDepositNote._();

  static const String _outgoingPrefix = 'Setor impian: ';
  static const String _incomingPrefix = 'Menabung target: ';
  static const String _separator = ' • ';

  /// Catatan pada Duit sumber yang dipotong.
  static String outgoing(String goalName, String? userNote) =>
      _build(_outgoingPrefix, goalName, userNote);

  /// Catatan pada Duit Pencapaian.
  static String incoming(String goalName, String? userNote) =>
      _build(_incomingPrefix, goalName, userNote);

  /// Catatan pada Duit Pencapaian saat duit target sudah dipakai.
  static String used(String goalName) => 'Dipakai: $goalName';

  /// Catatan pada Duit Pencapaian saat duit target dipindahkan ke Duit lain.
  static String movedOut(String goalName) => 'Dipindahkan: $goalName';

  /// Catatan pada Duit yang menerima duit dari target.
  static String movedIn(String goalName) => 'Dari target: $goalName';

  static String _build(String prefix, String goalName, String? userNote) =>
      userNote != null && userNote.isNotEmpty
          ? '$prefix$goalName$_separator$userNote'
          : '$prefix$goalName';

  /// Mengambil kembali catatan yang ditulis pengguna, tanpa awalan otomatis.
  static String userNote(String? note) {
    if (note == null) return '';
    if (!note.startsWith(_outgoingPrefix) &&
        !note.startsWith(_incomingPrefix)) {
      return note;
    }
    final index = note.indexOf(_separator);
    return index < 0 ? '' : note.substring(index + _separator.length);
  }
}
