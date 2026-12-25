import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:myduitgweh/core/constants/category_constants.dart';
import 'package:myduitgweh/core/providers/app_state_provider.dart';
import 'package:myduitgweh/core/services/backup_parser.dart';
import 'package:myduitgweh/core/services/backup_service.dart';
import 'package:myduitgweh/core/services/preferences_service.dart';
import 'package:myduitgweh/data/database/app_database.dart';
import 'package:myduitgweh/data/models/models.dart';
import 'package:myduitgweh/data/repositories/category_repository.dart';
import 'package:myduitgweh/data/repositories/drift_category_repository.dart';
import 'package:myduitgweh/data/repositories/drift_saving_goal_repository.dart';
import 'package:myduitgweh/data/repositories/drift_transaction_repository.dart';
import 'package:myduitgweh/data/repositories/drift_wallet_repository.dart';
import 'package:myduitgweh/data/repositories/providers.dart';
import 'package:myduitgweh/data/repositories/saving_goal_repository.dart';
import 'package:myduitgweh/data/repositories/transaction_repository.dart';
import 'package:myduitgweh/data/repositories/wallet_repository.dart';
import 'package:myduitgweh/features/home/providers/home_overview_provider.dart';
import 'package:myduitgweh/features/transactions/presentation/add_transaction_screen.dart';

import 'test_helpers.dart';

/// Id kategori bernama kembar ("Lainnya" & "Gaji") yang dihapus migrasi v7 lama.
const _lostIds = [9, 11, 14, 20, 21, 28, 31, 33];

final _date = DateTime(2026, 12, 2);

class _Env {
  _Env([AppDatabase? database])
      : db = database ?? AppDatabase(NativeDatabase.memory());

  final AppDatabase db;
  late final wallets = DriftWalletRepository(db);
  late final categories = DriftCategoryRepository(db);
  late final goals = DriftSavingGoalRepository(db);
  late final txs = DriftTransactionRepository(
    db,
    walletRepository: wallets,
    savingGoalRepository: goals,
    categoryRepository: categories,
  );

  Future<BackupService> backup() async => BackupService(
        db: db,
        prefs: await PreferencesService.create(),
        copies: temporaryCopies(),
      );

  /// Mencadangkan data saat ini lalu langsung memulihkannya.
  Future<BackupContents> exportThenRestore() async {
    final service = await backup();
    final contents =
        BackupParser.parse((await service.createBackup()).json);
    await service.restore(contents);
    return contents;
  }

  Future<int> addGoal([String name = 'Laptop']) => goals.insertSavingGoal(
        SavingGoalItem(name: name, targetAmount: 10000000, walletId: 1),
      );

  Future<int> addTx(
    int amount, {
    String type = 'income',
    int categoryId = 11,
    String ledger = 'daily',
  }) =>
      txs.insertTransaction(TransactionItem(
        type: type,
        amount: amount,
        categoryId: categoryId,
        walletId: 1,
        ledger: ledger,
        date: _date,
        createdAt: _date,
      ));

  Future<int> balance(String ledger) => txs.calculateLedgerBalance(ledger);

  Future<int> goalAmount(int id) async =>
      (await goals.getSavingGoalById(id))!.currentAmount;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('1. Pulihkan cadangan', () {
    test('Ekspor lalu impor mengembalikan semua data persis sama', () async {
      final env = _Env();
      addTearDown(env.db.close);
      final wallet = (await env.wallets.getWalletById(1))!;
      await env.wallets.updateWallet(wallet.copyWith(initialBalance: 500000));
      final goalId = await env.addGoal();
      await env.goals.insertSavingGoal(SavingGoalItem(
        name: 'Liburan',
        targetAmount: 3000000,
        deadline: DateTime(2027, 6, 1),
        walletId: 1,
      ));
      await env.addTx(1000000);
      await env.txs.depositToGoal(
          goalId: goalId, amount: 200000, sourceWalletId: 1, date: _date);

      Future<Map<String, dynamic>> export() async {
        final json = (await (await env.backup()).createBackup()).json;
        return (jsonDecode(json) as Map<String, dynamic>)
          ..remove('createdAt')
          ..remove('preferences');
      }

      final before = await export();
      final restored = await env.exportThenRestore();

      expect(restored.skippedReasons, isEmpty);
      expect(await export(), equals(before));
      expect(await env.balance('daily'), 1300000);
    });

    test('Dompet dengan type lama tetap berada di Duit yang benar', () async {
      final env = _Env();
      addTearDown(env.db.close);
      final wallet = (await env.wallets.getWalletById(2))!;
      await env.wallets
          .updateWallet(wallet.copyWith(type: 'cash', initialBalance: 75000));

      await env.exportThenRestore();

      expect(await env.wallets.getAllWallets(), hasLength(3));
      expect(await env.balance('balance'), 75000);
    });

    test('Cadangan v2 asli (snake_case) menggabungkan akun tanpa kehilangan',
        () async {
      final env = _Env();
      addTearDown(env.db.close);
      Map<String, dynamic> wallet(int id, String ledger, int initial) => {
            'id': id,
            'name': 'Akun $id',
            'type': ledger,
            'ledger': ledger,
            'initial_balance': initial,
            'created_at': '2026-10-01T08:00:00.000',
          };
      final contents = BackupParser.parse(jsonEncode({
        'appName': 'MyDuitGweh',
        'backupVersion': 2,
        'wallets': [
          wallet(1, 'daily', 100000),
          wallet(2, 'balance', 200000),
          wallet(3, 'balance', 300000),
        ],
        'categories': [
          {
            'id': 1,
            'name': 'Bank',
            'icon': 'account_balance_rounded',
            'color_hex': '#1E90FF',
            'type': 'income',
            'ledger': 'balance',
          },
        ],
        'savingGoals': <dynamic>[],
        'transactions': [
          {
            'id': 1,
            'type': 'income',
            'amount': 50000,
            'category_id': 1,
            'wallet_id': 3,
            'date': '2026-10-15T00:00:00.000',
            'ledger': 'balance',
            'created_at': '2026-10-15T00:00:00.000',
          },
        ],
      }));

      await (await env.backup()).restore(contents);
      expect(contents.skippedReasons, isEmpty);
      expect(await env.txs.getAllTransactions(), hasLength(1));
      expect(await env.balance('daily'), 100000);
      expect(await env.balance('balance'), 550000);
    });

    test('Setoran kembar bisa dihapus setelah restore', () async {
      final env = _Env();
      addTearDown(env.db.close);
      final goalId = await env.addGoal();
      for (var i = 0; i < 2; i++) {
        await env.txs.depositToGoal(
            goalId: goalId, amount: 50000, sourceWalletId: 1, date: _date);
      }
      await env.exportThenRestore();

      final deposit = (await env.txs.getTransactionsByLedger('goal')).first;
      expect(await env.txs.deleteTransaction(deposit.id!), 2);
      expect(await env.goalAmount(goalId), 50000);
      expect(await env.balance('daily'), -50000);
    });

    test('Cadangan dari aplikasi yang kehilangan kategori ikut diperbaiki',
        () async {
      final env = _Env();
      addTearDown(env.db.close);
      final lainnya = await env.addTx(1000, type: 'expense', categoryId: 33);
      final gaji = await env.addTx(2000, categoryId: 20);
      for (final id in _lostIds) {
        await env.categories.deleteCategory(id);
      }

      await env.exportThenRestore();

      expect(await env.categories.getAllCategories(),
          hasLength(CategoryConstants.allDefaultCategories.length));
      expect((await env.txs.getTransactionById(lainnya))!.categoryId, 9);
      expect((await env.txs.getTransactionById(gaji))!.categoryId, 11);
    });
  });

  group('2. Migrasi kategori', () {
    late Directory dir;
    late File file;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('mydg_migrasi');
      file = File('${dir.path}/db.sqlite');
    });
    tearDown(() => dir.delete(recursive: true));

    /// Menyiapkan database lama, lalu membukanya kembali agar migrasi berjalan.
    Future<_Env> migrateFrom(
      int version,
      Future<void> Function(_Env env) prepare,
    ) async {
      final old = _Env(AppDatabase(NativeDatabase(file)));
      await prepare(old);
      await old.db.customStatement('PRAGMA user_version = $version');
      await old.db.close();

      final migrated = _Env(AppDatabase(NativeDatabase(file)));
      addTearDown(migrated.db.close);
      return migrated;
    }

    test('v6 -> v8 tidak menghapus kategori maupun mengubah transaksi',
        () async {
      late List<CategoryItem> before;
      final env = await migrateFrom(6, (old) async {
        // Kategori buatan pengguna yang namanya sama dengan bawaan Duit lain
        await old.categories.insertCategory(const CategoryItem(
          name: 'Bonus',
          icon: 'star_rounded',
          colorHex: '#6C5CE7',
          type: 'income',
          ledger: 'saving',
        ));
        for (final id in _lostIds) {
          await old.addTx(1000 + id, categoryId: id);
        }
        before = await old.categories.getAllCategories();
      });

      expect(await env.categories.getAllCategories(), unorderedEquals(before));
      for (final tx in await env.txs.getAllTransactions()) {
        expect(tx.amount, 1000 + tx.categoryId);
      }
    });

    test('v6 -> v8 menggabungkan kategori bawaan yang salah label Duit',
        () async {
      late int mislabeled;
      final env = await migrateFrom(6, (old) async {
        mislabeled = await old.categories.insertCategory(const CategoryItem(
          name: 'Tagihan',
          icon: 'receipt_long_rounded',
          colorHex: '#E17055',
          type: 'expense',
        ));
        await old.addTx(5000,
            type: 'expense', categoryId: mislabeled, ledger: 'balance');
      });

      final tagihan = (await env.categories.getAllCategories())
          .where((c) => c.name == 'Tagihan')
          .toList();
      expect(tagihan.map((c) => c.ledger), ['balance']);
      expect((await env.txs.getAllTransactions()).single.categoryId,
          tagihan.single.id);
    });

    test('v7 -> v8 memulihkan kategori yang sudah terlanjur hilang', () async {
      late int gajiSaldo, lainnyaTabungan, lainnyaUtama;
      final env = await migrateFrom(7, (old) async {
        for (final id in _lostIds) {
          await old.categories.deleteCategory(id);
        }
        // Migrasi lama mengarahkan transaksi ke id 20 dan 33 yang ikut terhapus
        gajiSaldo = await old.addTx(1, categoryId: 20, ledger: 'balance');
        lainnyaTabungan = await old.addTx(2,
            type: 'expense', categoryId: 33, ledger: 'saving');
        lainnyaUtama = await old.addTx(3, type: 'expense', categoryId: 33);
      });

      final categories = await env.categories.getAllCategories();
      expect(categories,
          hasLength(CategoryConstants.allDefaultCategories.length));

      Future<String> categoryOf(int txId) async {
        final tx = (await env.txs.getTransactionById(txId))!;
        final c = categories.singleWhere((c) => c.id == tx.categoryId);
        return '${c.name}/${c.type}/${c.ledger}';
      }

      expect(await categoryOf(gajiSaldo), 'Gaji/income/balance');
      expect(await categoryOf(lainnyaTabungan), 'Lainnya/expense/saving');
      expect(await categoryOf(lainnyaUtama), 'Lainnya/expense/daily');
    });
  });

  group('3. Koreksi saldo setelah setor target', () {
    for (final sourceWalletId in [1, null]) {
      final label = sourceWalletId == null ? 'mandiri' : 'potong Duit Utama';

      test('Koreksi dan reset menghasilkan saldo yang diminta ($label)',
          () async {
        final env = _Env();
        addTearDown(env.db.close);
        await env.addTx(1000000);
        final goalId = await env.addGoal();
        await env.txs.depositToGoal(
            goalId: goalId, amount: 400000, sourceWalletId: sourceWalletId);

        expect(await env.txs.calculateWalletBalance(1),
            await env.balance('daily'));

        await env.txs.correctBalance(walletId: 1, actualBalance: 700000);
        expect(await env.balance('daily'), 700000);

        await env.txs.resetBalanceWithHistory(walletId: 1);
        expect(await env.balance('daily'), 0);
        expect(await env.goalAmount(goalId), 400000);
      });
    }

    test('Total "Semua" di Beranda tetap memuat Duit Pencapaian', () async {
      SharedPreferences.setMockInitialValues({'active_duit_type': 'semua'});
      final env = _Env();
      addTearDown(env.db.close);
      await env.addTx(1000000);
      final goalId = await env.addGoal();
      await env.txs
          .depositToGoal(goalId: goalId, amount: 400000, sourceWalletId: 1);

      final container = ProviderContainer(overrides: [
        preferencesServiceProvider
            .overrideWithValue(await PreferencesService.create()),
        appDatabaseProvider.overrideWithValue(env.db),
      ]);
      addTearDown(container.dispose);
      container.listen(homeOverviewProvider, (_, __) {});
      await container.read(walletsStreamProvider.future);
      await container.read(savingGoalsStreamProvider.future);
      await container.read(transactionsStreamProvider.future);

      final data = await container.read(homeOverviewProvider.future);
      expect(data.totalBalance, 1000000);
      expect(
        data.walletsWithBalance.singleWhere((w) => w.wallet.id == 1).balance,
        600000,
      );
    });
  });

  group('4. Edit setoran target', () {
    late _Env env;
    late int goalId;

    setUp(() async {
      env = _Env();
      await env.addTx(1000000);
      goalId = await env.addGoal();
      await env.txs.depositToGoal(
          goalId: goalId, amount: 400000, sourceWalletId: 1, date: _date);
    });
    tearDown(() => env.db.close());

    Future<TransactionItem> deposit() async =>
        (await env.txs.getTransactionsByLedger('goal')).single;

    for (final side in ['goal', 'daily']) {
      test('Ubah nominal dari sisi $side memperbarui kedua transaksi',
          () async {
        final tx = (await env.txs.getTransactionsByLedger(side))
            .singleWhere((t) => t.goalId == goalId);

        final updated = await env.txs.updateGoalDeposit(
          transactionId: tx.id!,
          goalId: goalId,
          amount: 250000,
          sourceWalletId: 1,
          note: 'Bonus',
          date: DateTime(2026, 12, 5),
        );

        expect(updated, isTrue);
        expect(await env.txs.getAllTransactions(), hasLength(3));
        expect(await env.goalAmount(goalId), 250000);
        expect(await env.balance('daily'), 750000);
        final incoming = await deposit();
        final outgoing = (await env.txs.findTransferPartner(incoming))!;
        expect(outgoing.transferPartnerId, incoming.id);
        expect(outgoing.amount, 250000);
        expect(outgoing.date, DateTime(2026, 12, 5));
        expect(incoming.note, 'Menabung target: Laptop • Bonus');
      });
    }

    test('Ganti target dan jadikan setoran mandiri', () async {
      final otherGoal = await env.addGoal('Sepeda');
      await env.txs.updateGoalDeposit(
        transactionId: (await deposit()).id!,
        goalId: otherGoal,
        amount: 300000,
        date: _date,
      );

      expect(await env.goalAmount(goalId), 0);
      expect(await env.goalAmount(otherGoal), 300000);
      expect(await env.balance('daily'), 1000000);
      expect((await deposit()).transferPartnerId, isNull);
      expect(await env.txs.getAllTransactions(), hasLength(2));
    });

    test('Target yang sudah tidak ada ditolak tanpa mengubah data', () async {
      final before = await env.txs.getAllTransactions();
      final updated = await env.txs.updateGoalDeposit(
        transactionId: (await deposit()).id!,
        goalId: 999,
        amount: 1,
        date: _date,
      );

      expect(updated, isFalse);
      expect(await env.txs.getAllTransactions(), before);
      expect(await env.goalAmount(goalId), 400000);
    });

    test('Hapus setoran mandiri tidak ikut menghapus belanja bernominal sama',
        () async {
      final expense = await env.addTx(50000, type: 'expense', categoryId: 1);
      await env.addTx(1); // Pemisah agar id tidak berdampingan
      await env.txs.depositToGoal(goalId: goalId, amount: 50000, date: _date);
      final standalone = (await env.txs.getTransactionsByLedger('goal'))
          .singleWhere((t) => t.amount == 50000);

      expect(await env.txs.deleteTransaction(standalone.id!), 1);
      expect(await env.txs.getTransactionById(expense), isNotNull);
    });
  });

  for (final side in ['goal', 'daily']) {
    testWidgets('4. Form edit dari sisi $side memperbarui, bukan menambah',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 3200);
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.reset);

      final wallets = InMemoryWalletRepository(seedInitialData: true);
      final categories = InMemoryCategoryRepository(seedInitialData: true);
      final goals = InMemorySavingGoalRepository(seedInitialData: false);
      final txs = InMemoryTransactionRepository(
        walletRepository: wallets,
        savingGoalRepository: goals,
        categoryRepository: categories,
      );
      final goalId = await goals.insertSavingGoal(const SavingGoalItem(
          name: 'Laptop', targetAmount: 10000000, walletId: 1));
      await txs.depositToGoal(
          goalId: goalId, amount: 400000, sourceWalletId: 1, note: 'Awal');
      final edited = (await txs.getTransactionsByLedger(side)).single;

      final router = GoRouter(
        initialLocation: '/edit',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => const Scaffold(body: Text('Layar awal')),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (_, __) =>
                    AddTransactionScreen(transactionToEdit: edited),
              ),
            ],
          ),
        ],
      );
      final prefs = await PreferencesService.create();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          walletRepositoryProvider.overrideWithValue(wallets),
          categoryRepositoryProvider.overrideWithValue(categories),
          savingGoalRepositoryProvider.overrideWithValue(goals),
          transactionRepositoryProvider.overrideWithValue(txs),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Harian'), findsNothing); // Jenis Duit terkunci
      expect(find.text('Awal'), findsOneWidget); // Tanpa awalan otomatis
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

      await tester.enterText(find.byType(TextField).first, '250000');
      await tester.tap(find.text('Perbarui Transaksi'));
      await tester.pumpAndSettle();

      expect(find.text('Layar awal'), findsOneWidget);
      final all = await txs.getAllTransactions();
      expect(all.map((t) => t.amount), [250000, 250000]);
      expect((await goals.getSavingGoalById(goalId))!.currentAmount, 250000);
      expect(await txs.calculateLedgerBalance('daily'), -250000);
    });
  }
}
