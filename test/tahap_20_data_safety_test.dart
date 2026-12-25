import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:myduitgweh/core/constants/backup_constants.dart';
import 'package:myduitgweh/core/constants/category_constants.dart';
import 'package:myduitgweh/core/services/auto_backup.dart';
import 'package:myduitgweh/core/services/backup_parser.dart';
import 'package:myduitgweh/core/services/backup_service.dart';
import 'package:myduitgweh/core/services/download_folder.dart';
import 'package:myduitgweh/core/services/local_copies.dart';
import 'package:myduitgweh/core/services/preferences_service.dart';
import 'package:myduitgweh/data/database/app_database.dart';
import 'package:myduitgweh/data/models/finance_data.dart';
import 'package:myduitgweh/data/models/models.dart';
import 'package:myduitgweh/data/repositories/drift_saving_goal_repository.dart';
import 'package:myduitgweh/data/repositories/drift_transaction_repository.dart';
import 'package:myduitgweh/data/repositories/drift_wallet_repository.dart';

import 'test_helpers.dart';

/// Database dan cadangan yang dibuat oleh kode asli setiap versi lama, berikut
/// saldo yang ditampilkan versi itu.
const _oldVersions = 'test/fixtures/versi_lama';

final _facts = (jsonDecode(File('$_oldVersions/fakta.json').readAsStringSync())
        as Map<String, dynamic>)
    .cast<String, Map<String, dynamic>>();

void _expectSameAsOldApp(FinanceData data, String version) {
  final facts = _facts[version]!;
  expect(
    {
      for (final l in ['daily', 'balance', 'saving', 'goal'])
        l: data.balanceOf(l),
      'transaksi': data.transactions.length,
      'target': data.goals.length,
    },
    {...facts}..removeWhere(
        (key, _) => const ['kategori', 'dompet', 'skema'].contains(key)),
  );
  expect(data.wallets.map((w) => w.ledger), ['daily', 'balance', 'saving']);

  final categoryIds = data.categories.map((c) => c.id).toSet();
  final walletIds = data.wallets.map((w) => w.id).toSet();
  for (final t in data.transactions) {
    expect(categoryIds, contains(t.categoryId));
    expect(walletIds, contains(t.walletId));
  }
  for (final def in CategoryConstants.allDefaultCategories) {
    expect(
      data.categories.where((c) =>
          c.name == def.name && c.type == def.type && c.ledger == def.ledger),
      hasLength(1),
      reason: 'kategori ${def.name}/${def.type}/${def.ledger}',
    );
  }
}

void _expectSameContent(FinanceData actual, FinanceData expected) {
  // Cadangan versi lama diurutkan menurut tanggal, database menurut id
  List<TransactionItem> byId(FinanceData data) =>
      [...data.transactions]..sort((a, b) => a.id!.compareTo(b.id!));
  expect(byId(actual), byId(expected));
  expect(byId(actual).map((t) => t.transferPartnerId),
      byId(expected).map((t) => t.transferPartnerId));
  expect(actual.goals, unorderedEquals(expected.goals));
  expect(actual.categories, unorderedEquals(expected.categories));
  // Waktu pembuatan dompet yang baru ditambahkan boleh berbeda
  (int?, String, String, int) essence(WalletItem w) =>
      (w.id, w.name, w.ledger, w.initialBalance);
  expect(actual.wallets.map(essence), expected.wallets.map(essence));
}

/// Database menyimpan waktu dunia, sedangkan berkas cadangan menyimpan jam
/// setempat. Contoh datanya dibuat di WIB, jadi keduanya hanya sama jika waktu
/// di database dibaca sebagai WIB, di mana pun tes ini dijalankan.
FinanceData _inWib(FinanceData data) {
  DateTime wib(DateTime time) {
    final t = time.toUtc().add(const Duration(hours: 7));
    return DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second);
  }

  return FinanceData(
    wallets: data.wallets,
    categories: data.categories,
    goals: [
      for (final g in data.goals)
        g.copyWith(deadline: g.deadline == null ? null : wib(g.deadline!)),
    ],
    transactions: [
      for (final t in data.transactions) t.copyWith(date: wib(t.date)),
    ],
  );
}

Future<BackupService> _backupService(
  AppDatabase db, {
  LocalCopies? copies,
}) async =>
    BackupService(
      db: db,
      prefs: await PreferencesService.create(),
      copies: copies ?? temporaryCopies(),
    );

/// Berkas cadangan kecil yang isinya bisa diganti per tes.
String _backupJson({
  Object? version = 3,
  List<Object?>? wallets,
  List<Object?> categories = const [],
  List<Object?> goals = const [],
  List<Object?> transactions = const [],
  Object? preferences,
}) =>
    jsonEncode({
      'appName': 'MyDuitGweh',
      'backupVersion': version,
      'preferences': preferences,
      'wallets': wallets ??
          [
            {'id': 1, 'name': 'Uang Utama', 'type': 'daily', 'ledger': 'daily'},
          ],
      'categories': categories,
      'savingGoals': goals,
      'transactions': transactions,
    });

Map<String, Object?> _tx([Map<String, Object?> changes = const {}]) => {
      'id': 1,
      'type': 'expense',
      'amount': 1000,
      'category_id': 1,
      'wallet_id': 1,
      'ledger': 'daily',
      'date': '2026-11-05T10:00:00.000',
      ...changes,
    };

class _FakeDownloads extends DownloadFolder {
  final saved = <String>[];
  bool isRefused = false;

  @override
  Future<void> save({
    required String day,
    required String time,
    required String json,
  }) async {
    if (isRefused) throw PlatformException(code: 'gagal', message: 'penuh');
    saved.add(json);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('1. Data dari setiap versi lama masuk utuh', () {
    late Directory folder;

    setUp(() => folder = temporaryFolder());

    /// Menaruh database versi lama seperti di HP saat aplikasi diperbarui.
    File oldDatabase(String version) =>
        File('$_oldVersions/$version.sqlite')
            .copySync(p.join(folder.path, AppDatabase.fileName));

    Future<FinanceData> openAndRead(File file) async {
      final db = AppDatabase.fromFile(
        file,
        copiesPath: p.join(folder.path, AppDatabase.copiesFolder),
      );
      try {
        return await db.readAll();
      } finally {
        await db.close();
      }
    }

    for (final version in _facts.keys) {
      test('$version lewat berkas cadangan', () async {
        final contents = await BackupService.read(
            File('$_oldVersions/$version.json').readAsBytesSync());
        expect(contents.skippedReasons, isEmpty);

        final db = memoryDatabase();
        await (await _backupService(db)).restore(contents);
        final restored = await db.readAll();

        _expectSameAsOldApp(restored, version);
        _expectSameContent(restored, contents.data);
        expect((await PreferencesService.create()).userName, 'Budi Contoh');
      });

      test('$version lewat pembaruan aplikasi langsung', () async {
        final file = oldDatabase(version);
        final upgraded = await openAndRead(file);
        _expectSameAsOldApp(upgraded, version);

        // Jalur cadangan harus menghasilkan data yang sama
        final viaBackup = await BackupService.read(
            File('$_oldVersions/$version.json').readAsBytesSync());
        _expectSameContent(_inWib(upgraded), viaBackup.data);

        // Dibuka lagi tidak mengubah apa pun
        final bytes = file.readAsBytesSync();
        _expectSameContent(await openAndRead(file), upgraded);
        expect(file.readAsBytesSync(), bytes);

        // Salinan utuh sebelum diperbarui tersimpan dan bisa dipulihkan
        final schema = _facts[version]!['skema'];
        final copies = await LocalCopies(() async => folder).list();
        expect(copies.map((c) => (p.basename(c.file.path), c.kind)), [
          ('sebelum_pembaruan_v$schema.sqlite', LocalCopyKind.beforeUpgrade),
        ]);
        final viaCopy =
            await BackupService.read(copies.single.file.readAsBytesSync());
        _expectSameContent(viaCopy.data, upgraded);
      });
    }

    test('Layar aplikasi menghitung saldo yang sama dengan versi lama',
        () async {
      final db = memoryDatabase();
      await (await _backupService(db)).restore(await BackupService.read(
          File('$_oldVersions/v1.1.0.json').readAsBytesSync()));
      final wallets = DriftWalletRepository(db);
      final txs = DriftTransactionRepository(
        db,
        walletRepository: wallets,
        savingGoalRepository: DriftSavingGoalRepository(db),
      );

      final facts = _facts['v1.1.0']!;
      for (final ledger in ['daily', 'balance', 'saving', 'goal']) {
        expect(await txs.calculateLedgerBalance(ledger), facts[ledger]);
      }
      for (final w in await wallets.getAllWallets()) {
        expect(await txs.calculateWalletBalance(w.id!), facts[w.ledger]);
      }
    });

    test('Cadangkan lalu pulihkan berkali-kali tidak mengubah apa pun',
        () async {
      final db = memoryDatabase();
      final service = await _backupService(db);
      await service.restore(await BackupService.read(
          File('$_oldVersions/skema5.json').readAsBytesSync()));
      final first = await service.createBackup();
      final before = await db.readAll();

      for (var i = 0; i < 3; i++) {
        final backup = await service.createBackup();
        await service.restore(BackupParser.parse(backup.json));
      }

      final after = await db.readAll();
      expect(after.wallets, before.wallets);
      _expectSameContent(after, before);
      expect((await service.createBackup()).fingerprint, first.fingerprint);
    });

    test('Pembaruan yang gagal di tengah jalan tidak mengubah data lama',
        () async {
      final file = oldDatabase('skema5');
      AppDatabase open(String sql) => AppDatabase(
          NativeDatabase(file, setup: (raw) => raw.execute(sql)));

      final failing = open('CREATE TRIGGER gagal BEFORE INSERT ON categories '
          "BEGIN SELECT RAISE(ABORT, 'simulasi disk rusak'); END");
      await expectLater(
          failing.readAll(), throwsA(predicate((e) => '$e'.contains('simulasi'))));
      await failing.close();

      // Setelah penyebabnya hilang, pembaruan diulang dari data yang utuh
      final retried = open('DROP TRIGGER gagal');
      _expectSameAsOldApp(await retried.readAll(), 'skema5');
      await retried.close();
    });

    test('Pembaruan tetap jalan walaupun salinannya tidak bisa ditulis',
        () async {
      final file = oldDatabase('v1.1.0');
      // Sebuah berkas menempati nama folder salinan
      File(p.join(folder.path, AppDatabase.copiesFolder)).writeAsStringSync('');
      _expectSameAsOldApp(await openAndRead(file), 'v1.1.0');
    });
  });

  group('2. Berkas cadangan yang tidak rapi', () {
    FinanceData read(String json) => BackupParser.parse(json).data;

    test('Penanda BOM dan nama kolom versi lama tetap terbaca', () async {
      final json = '\uFEFF${_backupJson(transactions: [_tx()])}';
      final contents =
          await BackupService.read(Uint8List.fromList(utf8.encode(json)));
      expect(contents.data.transactions.single.amount, 1000);
    });

    test('Angka berbentuk teks atau desimal tetap terbaca', () {
      final data = read(_backupJson(version: '3', transactions: [
        _tx({'amount': '25000', 'wallet_id': '1'}),
        _tx({'id': '2', 'amount': 1500.0}),
      ]));
      expect(data.transactions.map((t) => t.amount), [25000, 1500]);
      expect(data.balanceOf('daily'), -26500);
    });

    test('Id kembar atau hilang tidak membuang transaksi', () {
      final data = read(_backupJson(transactions: [
        _tx({'amount': 1}),
        _tx({'amount': 2}),
        _tx({'amount': 3, 'id': null}),
        _tx({'amount': 4, 'id': 7, 'transfer_partner_id': 50}),
      ]));
      expect(data.transactions.map((t) => t.amount), [1, 2, 3, 4]);
      expect(data.transactions.map((t) => t.id), [1, 51, 52, 7]);
    });

    test('Dompet dan kategori yang hilang diganti, bukan dibuang', () {
      final data = read(_backupJson(
        wallets: const [],
        transactions: [
          _tx({'wallet_id': 99, 'category_id': 88, 'ledger': 'balance'}),
          _tx({'id': 2, 'wallet_id': null, 'category_id': null}),
        ],
      ));
      expect(data.transactions, hasLength(2));
      expect(data.balanceOf('balance'), -1000);
      for (final t in data.transactions) {
        final category =
            data.categories.singleWhere((c) => c.id == t.categoryId);
        expect((category.name, category.ledger), ('Lainnya', t.ledger));
      }
    });

    test('Transaksi tanpa Duit mengikuti Duit dompetnya', () {
      final data = read(_backupJson(
        wallets: [
          {'id': 5, 'name': 'Bank', 'type': 'balance', 'initial_balance': 500},
        ],
        transactions: [
          _tx({'wallet_id': 5, 'ledger': null}),
        ],
      ));
      expect(data.transactions.single.ledger, 'balance');
      expect(data.balanceOf('balance'), -500);
    });

    test('Nama kepanjangan dipotong tanpa merusak emoji', () async {
      final longName = '${'a' * 49}😀 sisa';
      final data = read(_backupJson(
        categories: [
          {'id': 60, 'name': longName, 'type': 'expense', 'icon': 'star_rounded'},
        ],
        goals: [
          {'id': 1, 'name': 'b' * 300, 'target_amount': 1000},
        ],
      ));
      expect(data.categories.singleWhere((c) => c.id == 60).name, 'a' * 49);
      expect(data.goals.single.name, hasLength(100));

      final db = memoryDatabase();
      await db.replaceAll(data);
      expect((await db.readAll()).goals.single.name, hasLength(100));
    });

    test('Saldo awal negatif dan tanggal rusak tidak membuang data', () {
      final data = read(_backupJson(
        wallets: [
          {'id': 1, 'type': 'daily', 'ledger': 'daily', 'initial_balance': -500},
        ],
        transactions: [
          _tx({'date': 'kemarin', 'created_at': '2026-11-06T08:00:00.000'}),
        ],
      ));
      expect(data.balanceOf('daily'), -1500);
      expect(data.transactions.single.date, DateTime(2026, 11, 6, 8));
    });

    test('Baris yang benar-benar rusak dilaporkan, sisanya tetap masuk', () {
      final contents = BackupParser.parse(_backupJson(transactions: [
        _tx(),
        'bukan transaksi',
        _tx({'id': 2, 'amount': 0}),
        _tx({'id': 3, 'type': 'aneh'}),
        _tx({'id': 4, 'date': null}),
      ]));
      expect(contents.data.transactions, hasLength(1));
      expect(contents.skippedReasons, hasLength(4));
    });

    test('Pengaturan dengan isi aneh diabaikan', () async {
      final prefs = await PreferencesService.create();
      await prefs.setUserName('Sekarang');
      final service = await _backupService(memoryDatabase());
      await service.restore(BackupParser.parse(_backupJson(preferences: {
        'userName': 123,
        'themeMode': null,
        'historyFilter': 'weekly',
        'hideBalance': {'saldo': true, 'utama': 'ya'},
      })));
      expect(prefs.userName, 'Sekarang');
      expect(prefs.themeMode, 'system');
      expect(prefs.historyFilter, 'weekly');
      expect(prefs.isBalanceHiddenForDuit('saldo'), isTrue);
      expect(prefs.isBalanceHiddenForDuit('utama'), isFalse);
    });

    test('Target baru tidak memakai id target yang sudah dihapus', () async {
      final db = memoryDatabase();
      await db.replaceAll(read(_backupJson(transactions: [
        _tx({'goal_id': 7, 'transfer_partner_id': 90, 'ledger': 'goal'}),
      ])));

      final goalId = await DriftSavingGoalRepository(db).insertSavingGoal(
          const SavingGoalItem(name: 'Baru', targetAmount: 1, walletId: 1));
      final txId = await DriftTransactionRepository(db)
          .insertTransaction(read(_backupJson(transactions: [_tx()]))
              .transactions
              .single
              .withoutId());
      expect(goalId, greaterThan(7));
      expect(txId, greaterThan(90));
    });
  });

  group('3. Berkas database (.sqlite) sebagai cadangan', () {
    Matcher rejectedWith(String message) => throwsA(
        isA<BackupException>().having((e) => e.message, 'message', message));

    test('Database rusak atau terpotong ditolak dengan pesan jelas', () async {
      final bytes = File('$_oldVersions/v1.1.0.sqlite').readAsBytesSync();
      final scrambled = Uint8List.fromList(bytes)
        ..fillRange(100, bytes.length, 7);
      for (final broken in [scrambled, bytes.sublist(0, 4096)]) {
        await expectLater(BackupService.read(broken),
            rejectedWith(BackupConstants.errDamagedDatabase));
      }
    });

    test('Database dari versi aplikasi yang lebih baru ditolak', () async {
      final bytes = File('$_oldVersions/v1.1.0.sqlite').readAsBytesSync();
      ByteData.sublistView(bytes)
          .setUint32(60, AppDatabase.latestSchemaVersion + 1);
      await expectLater(BackupService.read(bytes),
          rejectedWith(BackupConstants.errNewerVersion));
    });

    test('Berkas lain ditolak', () async {
      for (final bytes in [
        Uint8List(0),
        Uint8List.fromList(utf8.encode('SQLite format 3')),
        Uint8List.fromList(List.filled(5000, 255)),
      ]) {
        await expectLater(BackupService.read(bytes),
            rejectedWith(BackupConstants.errInvalidBackup));
      }
    });
  });

  test('4. 10.000 transaksi dicadangkan dan dipulihkan utuh', () async {
    final notes = ['Makan siang', 'Bensin 😀', 'Kopi "susu"', null];
    final data = BackupParser.parse(_backupJson(transactions: [
      for (var i = 1; i <= 10000; i++)
        _tx({
          'id': i,
          'amount': i,
          'type': i.isEven ? 'income' : 'expense',
          'note': notes[i % 4],
          'date': DateTime(2020).add(Duration(hours: i * 5)).toIso8601String(),
        }),
    ])).data;
    final db = memoryDatabase();
    await db.replaceAll(data);
    final service = await _backupService(db);

    final backup = await service.createBackup();
    final contents = await BackupService.read(utf8.encode(backup.json));
    await service.restore(contents);

    _expectSameContent(await db.readAll(), data);
    expect(data.balanceOf('daily'), 5000);
    expect((await service.createBackup()).fingerprint, backup.fingerprint);
  });

  group('5. Salinan otomatis', () {
    late AppDatabase db;
    late LocalCopies copies;
    late PreferencesService prefs;
    late _FakeDownloads downloads;
    late AutoBackup autoBackup;

    setUp(() async {
      db = memoryDatabase();
      copies = temporaryCopies();
      prefs = await PreferencesService.create();
      downloads = _FakeDownloads();
      autoBackup = AutoBackup(
        backup: await _backupService(db, copies: copies),
        copies: copies,
        prefs: prefs,
        downloads: downloads,
      );
    });

    Future<void> addExpense(int amount) =>
        DriftTransactionRepository(db).insertTransaction(TransactionItem(
          type: 'expense',
          amount: amount,
          categoryId: 1,
          walletId: 1,
          date: DateTime(2026, 12, 1),
          createdAt: DateTime(2026, 12, 1),
        ));

    Future<FinanceData> latestCopy() async => (await BackupService.read(
            await (await copies.list()).first.file.readAsBytes()))
        .data;

    test('Data kosong tidak pernah menimpa salinan yang berisi', () async {
      await autoBackup.run();
      expect(await copies.list(), isEmpty);

      await addExpense(5000);
      await autoBackup.run();
      await db.resetAll();
      await autoBackup.run();
      expect((await latestCopy()).transactions.single.amount, 5000);
    });

    test('Hanya menulis jika datanya berubah', () async {
      await addExpense(5000);
      await autoBackup.run();
      final file = (await copies.list()).single.file;
      await file.setLastModified(DateTime(2026));

      await autoBackup.run();
      expect(await file.lastModified(), DateTime(2026));

      await addExpense(7000);
      await autoBackup.run();
      expect((await latestCopy()).balanceOf('daily'), -12000);
    });

    test('Tujuh hari terakhir disimpan, salinan pembaruan tidak dihapus',
        () async {
      await addExpense(5000);
      await autoBackup.run();
      final folder = (await copies.list()).single.file.parent;
      File old(String name, int day) =>
          File(p.join(folder.path, name))
            ..writeAsStringSync('{}')
            ..setLastModifiedSync(DateTime(2026, 1, day));
      for (var day = 1; day <= 9; day++) {
        old('harian_2026-01-0$day.json', day);
      }
      old('sebelum_pembaruan_v7.sqlite', 1);

      await addExpense(1);
      await autoBackup.run();

      final all = await copies.list();
      expect(all.where((c) => c.kind == LocalCopyKind.daily), hasLength(7));
      expect(all.last.kind, LocalCopyKind.beforeUpgrade);
    });

    test('Salinan ke Download hanya jika diaktifkan dan tidak pernah gagal',
        () async {
      await addExpense(5000);
      await autoBackup.run();
      expect(downloads.saved, isEmpty);
      expect(prefs.lastBackupAt, isNull);

      downloads.isRefused = true;
      await expectLater(autoBackup.enableDownloadCopy(),
          throwsA(isA<PlatformException>()));
      expect(prefs.isDownloadCopyEnabled, isFalse);

      downloads.isRefused = false;
      await autoBackup.enableDownloadCopy();
      expect(prefs.isDownloadCopyEnabled, isTrue);
      expect(prefs.lastBackupAt, isNotNull);
      await autoBackup.run();
      expect(downloads.saved, hasLength(1));

      // Kegagalan otomatis tidak mengganggu dan dicoba lagi berikutnya
      downloads.isRefused = true;
      await addExpense(1);
      await autoBackup.run();
      downloads.isRefused = false;
      await autoBackup.run();
      expect(downloads.saved, hasLength(2));
    });

    test('Data sebelum dipulihkan disalin dulu dan bisa dikembalikan',
        () async {
      await addExpense(5000);
      final service = await _backupService(db, copies: copies);
      await service.restore(BackupParser.parse(_backupJson()));
      expect((await db.readAll()).transactions, isEmpty);

      final copy = (await copies.list()).single;
      expect(copy.kind, LocalCopyKind.beforeRestore);
      await service.restore(await BackupService.read(
          await copy.file.readAsBytes()));
      expect((await db.readAll()).balanceOf('daily'), -5000);
    });

    test('Database bermasalah dipindahkan utuh, bukan dihapus', () async {
      final database = await copies.databaseFile();
      await database.writeAsString('rusak');
      await File('${database.path}-wal').writeAsString('sisa');

      await copies.setDatabaseAside();

      expect(await database.exists(), isFalse);
      expect(await File('${database.path}-wal').exists(), isFalse);
      final aside = (await copies.list()).single;
      expect(aside.kind, LocalCopyKind.damaged);
      expect(await aside.file.readAsString(), 'rusak');
      expect(await File('${aside.file.path}-wal').readAsString(), 'sisa');
    });
  });
}

extension on TransactionItem {
  TransactionItem withoutId() => TransactionItem(
        type: type,
        amount: amount,
        categoryId: categoryId,
        walletId: walletId,
        date: date,
        createdAt: createdAt,
      );
}
