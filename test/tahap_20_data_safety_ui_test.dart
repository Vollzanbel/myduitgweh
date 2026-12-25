import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:myduitgweh/app.dart';
import 'package:myduitgweh/core/providers/app_state_provider.dart';
import 'package:myduitgweh/core/providers/backup_providers.dart';
import 'package:myduitgweh/core/routes/app_router.dart';
import 'package:myduitgweh/core/services/backup_service.dart';
import 'package:myduitgweh/core/services/incoming_backup.dart';
import 'package:myduitgweh/core/services/local_copies.dart';
import 'package:myduitgweh/core/services/preferences_service.dart';
import 'package:myduitgweh/core/services/security_service.dart';
import 'package:myduitgweh/data/database/app_database.dart';
import 'package:myduitgweh/data/models/transaction_model.dart';
import 'package:myduitgweh/data/repositories/drift_transaction_repository.dart';
import 'package:myduitgweh/data/repositories/providers.dart';
import 'package:myduitgweh/features/backup/presentation/backup_settings_card.dart';
import 'package:myduitgweh/features/backup/presentation/restore_dialog.dart';

import 'test_helpers.dart';

final _oldBackup = File('test/fixtures/versi_lama/v1.1.0.json');

Future<void> _addExpenses(AppDatabase db, int count) async {
  for (var i = 0; i < count; i++) {
    await DriftTransactionRepository(db).insertTransaction(TransactionItem(
      type: 'expense',
      amount: 1000,
      categoryId: 1,
      walletId: 1,
      date: DateTime(2026, 12, 1),
      createdAt: DateTime(2026, 12, 1),
    ));
  }
}

bool _isShown(String text) => find.textContaining(text).evaluate().isNotEmpty;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PreferencesService prefs;
  late Directory folder;
  late LocalCopies copies;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'has_seen_onboarding': true});
    FlutterSecureStorage.setMockInitialValues({});
    prefs = await PreferencesService.create();
    folder = temporaryFolder();
    copies = LocalCopies(() async => folder);
    appRouter.go('/');
  });

  List<Override> overrides(AppDatabase db) => [
        preferencesServiceProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
        localCopiesProvider.overrideWithValue(copies),
        incomingBackupProvider
            .overrideWithValue(IncomingBackup(() async => folder)),
      ];

  void useTallScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2800);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  Future<void> passSplash(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  }

  Future<void> pumpApp(WidgetTester tester, List<Override> overrides) async {
    useTallScreen(tester);
    await tester.pumpWidget(ProviderScope(
      overrides: overrides,
      child: const MyDuitGwehApp(),
    ));
    await passSplash(tester);
  }

  group('Pulihkan data', () {
    Future<void> openRestore(
      WidgetTester tester,
      AppDatabase db,
      Uint8List bytes, {
      bool isLocked = false,
    }) async {
      useTallScreen(tester);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          ...overrides(db),
          isAppLockedProvider.overrideWith((ref) => isLocked),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => readAndRestoreBackup(
                context,
                () => BackupService.read(bytes),
              ),
              child: const Text('Buka'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
    }

    testWidgets('Menampilkan saldo dulu, lalu mengganti data setelah setuju',
        (tester) async {
      final db = memoryDatabase();
      await openRestore(tester, db, _oldBackup.readAsBytesSync());

      expect(find.text('Pulihkan Data Ini?'), findsOneWidget);
      expect(find.textContaining('53 transaksi'), findsOneWidget);
      expect(find.text('Rp 886.500'), findsOneWidget);
      expect(find.text('Rp 1.275.000'), findsOneWidget);
      expect((await db.readAll()).isEmpty, isTrue);

      await tester.tap(find.text('Pulihkan'));
      await pumpUntil(tester, () => _isShown('Pemulihan Berhasil'));
      expect((await db.readAll()).transactions, hasLength(53));
      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('Batal tidak mengubah apa pun, dan cadangan tua diperingatkan',
        (tester) async {
      final db = memoryDatabase();
      await _addExpenses(db, 60);
      await openRestore(tester, db, _oldBackup.readAsBytesSync());
      expect(find.textContaining('sekarang berisi 60 transaksi'), findsOneWidget);

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect((await db.readAll()).transactions, hasLength(60));
    });

    testWidgets('Dialog tidak muncul selama aplikasi terkunci', (tester) async {
      final db = memoryDatabase();
      await openRestore(tester, db, _oldBackup.readAsBytesSync(),
          isLocked: true);
      expect(find.byType(AlertDialog), findsNothing);

      ProviderScope.containerOf(tester.element(find.text('Buka')))
          .read(isAppLockedProvider.notifier)
          .state = false;
      await tester.pumpAndSettle();
      expect(find.text('Pulihkan Data Ini?'), findsOneWidget);
    });

    testWidgets('Berkas yang salah hanya memunculkan pesan', (tester) async {
      final db = memoryDatabase();
      await openRestore(tester, db, Uint8List.fromList([1, 2, 3]));
      expect(find.text('Berkas Tidak Sesuai'), findsOneWidget);
      expect(find.textContaining('Data Anda tidak berubah'), findsOneWidget);
    });

    testWidgets('Kegagalan menulis ditampilkan dan data lama tetap ada',
        (tester) async {
      final db = memoryDatabase();
      await _addExpenses(db, 2);
      await db.customStatement('CREATE TRIGGER gagal BEFORE INSERT ON wallets '
          "BEGIN SELECT RAISE(ABORT, 'simulasi disk rusak'); END");
      await openRestore(tester, db, _oldBackup.readAsBytesSync());

      await tester.tap(find.text('Pulihkan'));
      await pumpUntil(tester, () => _isShown('Pemulihan Gagal'));
      expect(find.textContaining('tidak berubah'), findsOneWidget);
      expect((await db.readAll()).transactions, hasLength(2));
    });
  });

  group('Pengingat cadangan di Beranda', () {
    testWidgets('Muncul setelah ada data dan bisa ditunda', (tester) async {
      final db = memoryDatabase();
      await _addExpenses(db, 5);
      await pumpApp(tester, overrides(db));

      expect(find.textContaining('belum pernah dicadangkan'), findsOneWidget);
      await tester.tap(find.text('Nanti'));
      await tester.pumpAndSettle();
      expect(find.textContaining('belum pernah dicadangkan'), findsNothing);
      expect(prefs.backupReminderAfter!.isAfter(DateTime.now()), isTrue);
    });

    testWidgets('Tidak muncul untuk pengguna baru atau yang baru mencadangkan',
        (tester) async {
      final db = memoryDatabase();
      await _addExpenses(db, 4);
      await pumpApp(tester, overrides(db));
      expect(find.text('Cadangkan Sekarang'), findsNothing);

      await prefs.setLastBackupAt(
          DateTime.now().subtract(const Duration(days: 3)));
      await _addExpenses(db, 4);
      await tester.pumpAndSettle();
      expect(find.text('Cadangkan Sekarang'), findsNothing);
    });
  });

  testWidgets('Salinan ke Download baru aktif setelah berhasil ditulis',
      (tester) async {
    var isRefused = true;
    final saved = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('myduitgweh/unduhan'),
      (call) async {
        if (call.method == 'didukung') return true;
        if (isRefused) throw PlatformException(code: 'gagal', message: 'penuh');
        saved.add((call.arguments as Map)['isi'] as String);
        return null;
      },
    );
    await tester.pumpWidget(ProviderScope(
      overrides: overrides(memoryDatabase()),
      child: const MaterialApp(home: Scaffold(body: BackupSettingsCard())),
    ));
    await tester.pumpAndSettle();
    bool isOn() => tester.widget<Switch>(find.byType(Switch)).value;

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.textContaining('tidak bisa ditulis: penuh'), findsOneWidget);
    expect(isOn(), isFalse);

    isRefused = false;
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(isOn(), isTrue);
    expect(saved.single, contains('"appName": "MyDuitGweh"'));
    expect(find.text('Terakhir hari ini'), findsOneWidget);
  });

  group('Database tidak bisa dibuka', () {
    late File database;

    setUp(() => database = File(p.join(folder.path, AppDatabase.fileName))
      ..writeAsStringSync('bukan database' * 500));

    List<Override> withBrokenDatabase() => [
          ...overrides(memoryDatabase())..removeAt(1),
          appDatabaseProvider.overrideWith((ref) {
            final db = testDatabase(NativeDatabase(database));
            ref.onDispose(db.close);
            return db;
          }),
        ];

    /// Berkas database harus dilepas sebelum foldernya bisa dihapus.
    Future<void> closeApp(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(const SizedBox());
    }

    testWidgets('Mulai kosong tidak menghapus berkas lama', (tester) async {
      await pumpApp(tester, withBrokenDatabase());
      expect(find.text('Data belum bisa dibuka'), findsOneWidget);

      await tester.tap(find.text('Coba Lagi'));
      await passSplash(tester);
      expect(find.text('Data belum bisa dibuka'), findsOneWidget);

      await tester.tap(find.text('Mulai dengan data kosong'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mulai Kosong'));
      await pumpUntil(tester, () => _isShown('Halo'));

      final aside = (await tester.runAsync(copies.list))!.single;
      expect(aside.kind, LocalCopyKind.damaged);
      expect(aside.file.readAsStringSync(), startsWith('bukan database'));
      await closeApp(tester);
    });

    testWidgets('Data kembali dari salinan otomatis', (tester) async {
      await tester.runAsync(() => copies.save(
          LocalCopyKind.daily, _oldBackup.readAsStringSync()));
      await pumpApp(tester, withBrokenDatabase());

      await tester.tap(find.text('Pulihkan dari Salinan Otomatis'));
      await pumpUntil(tester, () => _isShown('Lihat & Pulihkan'));
      await tester.tap(find.text('Lihat & Pulihkan'));
      await pumpUntil(tester, () => _isShown('53 transaksi'));
      await tester.tap(find.text('Pulihkan'));
      await pumpUntil(tester, () => _isShown('Pemulihan Berhasil'));
      await tester.tap(find.text('Selesai'));
      await pumpUntil(tester, () => _isShown('Halo, Budi Contoh!'));
      await closeApp(tester);
    });
  });

  group('Kunci PIN', () {
    Future<void> typePin(WidgetTester tester, String pin) async {
      for (final digit in pin.split('')) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    testWidgets('PIN yang hilang dari HP tidak mengunci pemilik data',
        (tester) async {
      await prefs.setIsPinEnabled(true);
      await pumpApp(tester, overrides(memoryDatabase()));

      expect(find.textContaining('Halo'), findsOneWidget);
      expect(find.textContaining('PIN Anda tidak ditemukan'), findsOneWidget);
      expect(prefs.isPinEnabled, isFalse);
    });

    testWidgets('Cadangan kiriman baru ditawarkan setelah PIN benar',
        (tester) async {
      await SecurityService().savePin('2580');
      await prefs.setIsPinEnabled(true);
      final incoming = File(p.join(folder.path, IncomingBackup.fileName))
        ..writeAsBytesSync(_oldBackup.readAsBytesSync());
      final db = memoryDatabase();
      await pumpApp(tester, overrides(db));

      expect(find.text('Pulihkan Data Ini?'), findsNothing);
      await typePin(tester, '1111');
      expect(find.textContaining('Sisa percobaan: 4'), findsOneWidget);
      await typePin(tester, '2580');
      await pumpUntil(tester, () => _isShown('Pulihkan Data Ini?'));
      expect(incoming.existsSync(), isFalse);

      await tester.tap(find.text('Pulihkan'));
      await pumpUntil(tester, () => _isShown('Pemulihan Berhasil'));
      expect((await db.readAll()).transactions, hasLength(53));
    });

    testWidgets('Layar kunci tidak bertumpuk jika ditinggal berkali-kali',
        (tester) async {
      await SecurityService().savePin('2580');
      await prefs.setIsPinEnabled(true);
      await pumpApp(tester, overrides(memoryDatabase()));
      await typePin(tester, '2580');
      expect(find.textContaining('Halo'), findsOneWidget);

      final container = ProviderScope.containerOf(
          tester.element(find.byType(MaterialApp)));
      container.read(isAppLockedProvider.notifier).state = true;
      appRouter.push('/kunci-pin');
      await tester.pumpAndSettle();
      await typePin(tester, '2580');
      expect(find.text('Lupa PIN?'), findsNothing);
      expect(container.read(isAppLockedProvider), isFalse);
    });

    test('Hitungan salah PIN bertahan setelah aplikasi ditutup', () async {
      final first = SecurityService();
      await first.savePin('2580');
      for (var i = 0; i < 5; i++) {
        await first.verifyPin('0000');
      }

      final reopened = SecurityService();
      await reopened.ready;
      expect(reopened.isLockedOut, isTrue);
      expect(await reopened.verifyPin('2580'), isFalse);
    });

    test('Jeda makin lama setiap kali salah lagi, paling lama 15 menit',
        () async {
      Future<int> secondsAfter(int failures) async {
        final expired = DateTime(2026).millisecondsSinceEpoch;
        FlutterSecureStorage.setMockInitialValues(
            {'secure_pin_attempts': '${failures - 1}|$expired'});
        final security = SecurityService();
        await const FlutterSecureStorage()
            .write(key: 'secure_pin_hash', value: 'x');
        await const FlutterSecureStorage()
            .write(key: 'secure_pin_salt', value: 'y');
        await security.verifyPin('0000');
        return security.lockoutSecondsRemaining;
      }

      expect(await secondsAfter(4), 0);
      expect(await secondsAfter(5), 30);
      expect(await secondsAfter(6), 60);
      expect(await secondsAfter(7), 300);
      expect(await secondsAfter(8), 900);
      expect(await secondsAfter(50), 900);
    });

    test('Jam HP yang dimundurkan tidak memperpanjang jeda', () async {
      final farFuture = DateTime(2099).millisecondsSinceEpoch;
      FlutterSecureStorage.setMockInitialValues(
          {'secure_pin_attempts': '5|$farFuture'});
      final security = SecurityService();
      await security.ready;
      expect(security.lockoutSecondsRemaining, 30);
    });
  });
}
