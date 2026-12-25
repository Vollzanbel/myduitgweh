import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection, QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myduitgweh/core/services/local_copies.dart';
import 'package:myduitgweh/data/database/app_database.dart';

/// Folder sementara yang dihapus lagi setelah tes selesai.
Directory temporaryFolder() {
  final folder = Directory.systemTemp.createTempSync('mydg');
  addTearDown(() => folder.deleteSync(recursive: true));
  return folder;
}

LocalCopies temporaryCopies() {
  final folder = temporaryFolder();
  return LocalCopies(() async => folder);
}

/// Database di memori yang ditutup setelah tes selesai.
AppDatabase memoryDatabase() {
  final db = testDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  return db;
}

/// Tes widget menolak timer yang tersisa, jadi stream database ditutup langsung.
AppDatabase testDatabase(QueryExecutor executor) => AppDatabase(
    DatabaseConnection(executor, closeStreamsSynchronously: true));

/// Menunggu sampai [isDone]. Diperlukan jika kode yang diuji membaca atau
/// menulis berkas, karena itu tidak berjalan di waktu palsu tes widget.
Future<void> pumpUntil(WidgetTester tester, bool Function() isDone) async {
  for (var i = 0; i < 250 && !isDone(); i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(isDone(), isTrue, reason: 'Ditunggu 5 detik tapi belum selesai');
}
