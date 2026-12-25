import 'dart:async';

import 'package:google_fonts/google_fonts.dart';

/// Dijalankan otomatis oleh `flutter test` sebelum setiap berkas tes.
///
/// Sama seperti di aplikasi, font hanya boleh berasal dari assets/fonts.
/// Ketebalan huruf yang belum ada berkasnya akan menggagalkan tes.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  await testMain();
}
