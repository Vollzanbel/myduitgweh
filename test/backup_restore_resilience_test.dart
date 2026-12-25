import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:myduitgweh/core/constants/backup_constants.dart';
import 'package:myduitgweh/core/services/backup_parser.dart';
import 'package:myduitgweh/core/services/backup_service.dart';
import 'package:myduitgweh/core/services/local_copies.dart';
import 'package:myduitgweh/core/services/preferences_service.dart';
import 'package:myduitgweh/data/database/app_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Tahap 14b: Format Cadangan (Backup & Restore Resilience) Tests', () {
    late AppDatabase db;
    late Directory folder;
    late PreferencesService prefsService;
    late BackupService backupService;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefsService = await PreferencesService.create();
      db = AppDatabase(NativeDatabase.memory());
      folder = await Directory.systemTemp.createTemp('mydg');
      backupService = BackupService(
        db: db,
        prefs: prefsService,
        copies: LocalCopies(() async => folder),
      );
    });

    tearDown(() async {
      await db.close();
      await folder.delete(recursive: true);
    });

    String fixture(String name) =>
        File('test/fixtures/$name.json').readAsStringSync();

    Matcher rejectedWith(String message) => throwsA(
        isA<BackupException>().having((e) => e.message, 'message', message));

    // 1. Verifikasi pembuatan backup memuat backupVersion, appVersion, createdAt
    test('1. Cadangan memuat backupVersion, appVersion, dan tanggal pembuatan', () async {
      final jsonStr = (await backupService.createBackup()).json;
      expect(jsonStr, contains('"appName": "${BackupConstants.appIdentifier}"'));
      expect(jsonStr, contains('"backupVersion": ${BackupConstants.currentBackupVersion}'));
      expect(jsonStr, contains('"appVersion": "${BackupConstants.currentAppVersion}"'));
      expect(jsonStr, contains('"createdAt":'));
    });

    // (a) Backup versi lama berhasil di-import ke format terbaru
    test('(a) Backup versi lama (v0 legacy) berhasil dimigrasi dan di-import ke format terbaru', () async {
      final contents = BackupParser.parse(fixture('backup_v0_legacy'));
      await backupService.restore(contents);

      final data = await db.readAll();
      expect(contents.skippedReasons, isEmpty);
      expect(data.wallets.map((w) => w.ledger), ['daily', 'balance', 'saving']);
      expect(data.wallets.first.initialBalance, 50000);
      expect(data.transactions, hasLength(1));
      expect(data.transactions.single.amount, 20000);
      expect(prefsService.userName, 'Pengguna Lama');
    });

    // (b) Kolom hilang diisi nilai bawaan yang masuk akal
    // (c) Kolom tak dikenal diabaikan tanpa error
    test('(b & c) Kolom hilang diisi nilai bawaan dan kolom tak dikenal diabaikan tanpa error', () async {
      final contents = BackupParser.parse(fixture('backup_tolerant'));
      await backupService.restore(contents);
      final data = await db.readAll();

      // Wallets: type default 'balance', initialBalance default 0
      expect(data.wallets, hasLength(3));
      expect(data.wallets.firstWhere((w) => w.ledger == 'balance').initialBalance, 0);

      // Categories: name 'Makanan', type default 'expense', icon default 'category_rounded'
      final c = data.categories.singleWhere((c) => c.name == 'Makanan');
      expect(c.type, 'expense');
      expect(c.icon, 'category_rounded');

      // SavingGoals: Target 1 (negatif) dilewati, Target 2 (valid) dipulihkan
      expect(data.goals.single.name, 'Target Valid');
      expect(data.goals.single.targetAmount, 1000000);

      // Transactions: TX1 (-25k) dilewati, TX2 (wallet 99999 tidak ada) dilewati, TX3 dipulihkan
      expect(data.transactions.single.amount, 75000);
      expect(data.transactions.single.note, 'Transaksi valid dengan kolom tak dikenal');

      // Memverifikasi jumlah dan alasan data yang dilewati
      final reasons = contents.skippedReasons;
      expect(reasons, hasLength(3));
      expect(reasons, contains(contains('nominal harus lebih besar dari 0')));
      expect(reasons, contains(contains('99999')));
      expect(reasons, contains(contains('nominal target negatif')));
    });

    // (d) Versi lebih baru ditolak tanpa crash dengan pesan ramah
    test('(d) Versi lebih baru (v99) ditolak tanpa crash dengan pesan ramah', () {
      expect(() => BackupParser.parse(fixture('backup_future_v99')),
          rejectedWith(BackupConstants.errNewerVersion));
    });

    // (e) File rusak atau bukan JSON ditolak tanpa mengubah data
    test('(e) File rusak atau bukan cadangan ditolak tanpa mengubah data yang ada', () async {
      final before = (await db.readAll()).checksum;
      for (final text in [
        fixture('backup_corrupt'),
        '',
        '[]',
        '{"appName":"AplikasiLain","backupVersion":1}',
        '{"appName":"MyDuitGweh"}',
      ]) {
        expect(() => BackupParser.parse(text),
            rejectedWith(BackupConstants.errInvalidBackup));
      }
      expect((await db.readAll()).checksum, before);
    });

    // (f) Kegagalan di tengah import tidak mengubah data lama
    test('(f) Kegagalan di tengah import membatalkan perubahan dan data lama tetap utuh', () async {
      await backupService.restore(BackupParser.parse(fixture('backup_v3')));
      final before = await db.readAll();
      expect(before.transactions, isNotEmpty);
      await prefsService.setUserName('Nama Sekarang');

      // Simulasi database gagal menulis tepat pada transaksi cadangan
      await db.customStatement(
        "CREATE TRIGGER gagal BEFORE INSERT ON transactions BEGIN SELECT RAISE(ABORT, 'simulasi disk rusak'); END",
      );
      await expectLater(
        backupService.restore(BackupParser.parse(fixture('backup_v1'))),
        throwsA(isA<BackupException>().having((e) => e.message, 'message',
            contains('data Anda saat ini tidak berubah'))),
      );

      final after = await db.readAll();
      expect(after.wallets, before.wallets);
      expect(after.categories, before.categories);
      expect(after.goals, before.goals);
      expect(after.transactions, before.transactions);
      expect(prefsService.userName, 'Nama Sekarang');
    });
  });
}
