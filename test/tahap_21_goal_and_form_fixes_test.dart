import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:myduitgweh/core/constants/app_constants.dart';
import 'package:myduitgweh/core/providers/app_state_provider.dart';
import 'package:myduitgweh/core/services/backup_parser.dart';
import 'package:myduitgweh/core/services/backup_service.dart';
import 'package:myduitgweh/core/services/preferences_service.dart';
import 'package:myduitgweh/core/utils/name_length_formatter.dart';
import 'package:myduitgweh/data/database/app_database.dart';
import 'package:myduitgweh/data/models/models.dart';
import 'package:myduitgweh/data/repositories/drift_category_repository.dart';
import 'package:myduitgweh/data/repositories/drift_saving_goal_repository.dart';
import 'package:myduitgweh/data/repositories/drift_transaction_repository.dart';
import 'package:myduitgweh/data/repositories/drift_wallet_repository.dart';
import 'package:myduitgweh/data/repositories/providers.dart';
import 'package:myduitgweh/features/home/presentation/home_screen.dart';
import 'package:myduitgweh/features/transactions/presentation/add_transaction_screen.dart';
import 'package:myduitgweh/features/transactions/presentation/history_screen.dart';
import 'package:myduitgweh/features/wallets/presentation/goals_ledger_screen.dart';

import 'test_helpers.dart';

/// Menahan setiap penyimpanan sampai tes melepaskannya.
class _SlowTransactions extends DriftTransactionRepository {
  _SlowTransactions(super.db, {super.walletRepository});

  final gate = Completer<void>();
  bool isFailing = false;

  @override
  Future<int> insertTransaction(TransactionItem transaction) async {
    if (isFailing) throw StateError('penyimpanan penuh');
    await gate.future;
    return super.insertTransaction(transaction);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late DriftSavingGoalRepository goals;
  late DriftTransactionRepository txs;
  final now = DateTime.now();
  final yearStart = DateTime(now.year);
  final yearEnd = DateTime(now.year, 12, 31);

  setUp(() {
    SharedPreferences.setMockInitialValues({'active_duit_type': 'semua'});
    db = memoryDatabase();
    goals = DriftSavingGoalRepository(db);
    txs = DriftTransactionRepository(
      db,
      walletRepository: DriftWalletRepository(db),
      savingGoalRepository: goals,
      categoryRepository: DriftCategoryRepository(db),
    );
  });

  Future<int> addTx(int amount, {String type = 'income'}) =>
      txs.insertTransaction(TransactionItem(
        type: type,
        amount: amount,
        categoryId: type == 'income' ? 11 : 1,
        walletId: 1,
        date: now,
        createdAt: now,
      ));

  Future<int> addGoal({int target = 10000000, int current = 0}) =>
      goals.insertSavingGoal(SavingGoalItem(
        name: 'Laptop',
        targetAmount: target,
        currentAmount: current,
        walletId: 1,
      ));

  Future<int> totalMoney() async => [
        for (final ledger in ['daily', 'balance', 'saving', 'goal'])
          await txs.calculateLedgerBalance(ledger),
      ].fold<int>(0, (sum, balance) => sum + balance);

  Future<(int, int)> incomeAndExpense(String? ledger) async => (
        await txs.getTotalIncomeByDateRange(yearStart, yearEnd, ledger: ledger),
        await txs.getTotalExpenseByDateRange(yearStart, yearEnd,
            ledger: ledger),
      );

  test('Setoran target bukan pengeluaran saat melihat Semua Duit', () async {
    await addTx(1000000);
    await addTx(50000, type: 'expense');
    final goalId = await addGoal();
    await txs.depositToGoal(goalId: goalId, amount: 400000, sourceWalletId: 1);
    await txs.depositToGoal(goalId: goalId, amount: 25000);

    expect(await incomeAndExpense(null), (1025000, 50000));
    expect(await incomeAndExpense('all'), (1025000, 50000));
    expect(await incomeAndExpense('daily'), (1000000, 450000));
    expect(await incomeAndExpense('goal'), (425000, 0));
    expect(await txs.getTotalByCategory(yearStart, yearEnd), {1: 50000});
    expect(
      await txs.getTotalByCategory(yearStart, yearEnd, ledger: 'daily'),
      {1: 50000, 9: 400000},
    );
  });

  group('Hapus target yang masih berisi duit', () {
    late int goalId;

    setUp(() async {
      await addTx(1000000);
      goalId = await addGoal();
      await txs.depositToGoal(
          goalId: goalId, amount: 400000, sourceWalletId: 1);
    });

    test('Dipindahkan: total duit tetap dan riwayat setoran tidak hilang',
        () async {
      await txs.closeGoal(goalId: goalId, returnToWalletId: 2);

      expect(await goals.getAllSavingGoals(), isEmpty);
      expect(await totalMoney(), 1000000);
      expect(await txs.calculateLedgerBalance('daily'), 600000);
      expect(await txs.calculateLedgerBalance('balance'), 400000);
      expect(await incomeAndExpense(null), (1000000, 0));

      final all = await txs.getAllTransactions();
      expect(all, hasLength(5));
      final received = all.singleWhere((t) => t.ledger == 'balance');
      final sent = (await txs.findTransferPartner(received))!;
      expect(received.note, 'Dari target: Laptop');
      expect((sent.ledger, sent.type, sent.amount), ('goal', 'expense', 400000));
      expect(sent.transferPartnerId, received.id);
      final category =
          await DriftCategoryRepository(db).getCategoryById(received.categoryId);
      expect(
        (category!.name, category.type, category.ledger),
        ('Lainnya', 'income', 'balance'),
      );
    });

    test('Sudah dipakai: tercatat sebagai pengeluaran', () async {
      await txs.closeGoal(goalId: goalId);

      expect(await totalMoney(), 600000);
      expect(await incomeAndExpense(null), (1000000, 400000));
      expect(await txs.getAllTransactions(), hasLength(4));
    });

    test('Target kosong dihapus tanpa menambah catatan', () async {
      final emptyGoal = await addGoal();
      final before = await txs.getAllTransactions();
      await txs.closeGoal(goalId: emptyGoal, returnToWalletId: 1);

      expect(await goals.getSavingGoalById(emptyGoal), isNull);
      expect(await txs.getAllTransactions(), before);
    });

    test('Gagal di tengah jalan tidak mengubah apa pun', () async {
      final before = (await db.readAll()).checksum;
      await expectLater(
        txs.closeGoal(goalId: goalId, returnToWalletId: 999),
        throwsStateError,
      );
      expect((await db.readAll()).checksum, before);
    });

    test('Catatannya ikut tersimpan di cadangan', () async {
      await txs.closeGoal(goalId: goalId, returnToWalletId: 1);
      final service = BackupService(
        db: db,
        prefs: await PreferencesService.create(),
        copies: temporaryCopies(),
      );
      final contents = BackupParser.parse((await service.createBackup()).json);

      expect(contents.skippedReasons, isEmpty);
      expect(contents.data.checksum, (await db.readAll()).checksum);
      expect(contents.data.balanceOf('daily'), 1000000);
    });

    test('Menghapus pindahan mengembalikan saldo penerimanya', () async {
      await txs.closeGoal(goalId: goalId, returnToWalletId: 2);
      final received = (await txs.getTransactionsByLedger('balance')).single;

      expect(await txs.deleteTransaction(received.id!), 2);
      expect(await txs.calculateLedgerBalance('balance'), 0);
    });
  });

  test('Hapus satu setoran hanya mengurangi sebesar setoran itu', () async {
    // Target kecil yang sudah jauh terlampaui
    final goalId = await addGoal(target: 1000, current: 90000);
    await txs.depositToGoal(goalId: goalId, amount: 10000);
    final deposit = (await txs.getTransactionsByLedger('goal')).single;

    await txs.deleteTransaction(deposit.id!);
    expect((await goals.getSavingGoalById(goalId))!.currentAmount, 90000);
  });

  test('Batas panjang nama mengikuti cara database menghitung', () async {
    final formatter = NameLengthFormatter(NameLengthFormatter.category);
    String type(String text) => formatter
        .formatEditUpdate(
          const TextEditingValue(text: 'lama'),
          TextEditingValue(text: text),
        )
        .text;

    expect(type('a' * 50), 'a' * 50);
    expect(type('a' * 51), 'lama');
    expect(type('🎉' * 25), '🎉' * 25);
    expect(type('🎉' * 26), 'lama');

    // Tepat di batas harus benar-benar diterima database
    final id = await DriftCategoryRepository(db).insertCategory(CategoryItem(
      name: '🎉' * 25,
      icon: 'star_rounded',
      colorHex: '#F9A826',
      type: 'expense',
    ));
    expect(id, greaterThan(0));
  });

  group('Tampilan', () {
    Future<void> pumpScreen(
      WidgetTester tester,
      Widget screen, {
      List<Override> overrides = const [],
    }) async {
      tester.view.physicalSize = const Size(1080, 3200);
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/uji',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => const Scaffold(body: Text('Layar awal')),
            routes: [GoRoute(path: 'uji', builder: (_, __) => screen)],
          ),
        ],
      );
      final prefs = await PreferencesService.create();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
          ...overrides,
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();
    }

    Future<TransactionItem> fundedGoalDeposit() async {
      final goalId = await addGoal();
      await txs.depositToGoal(
          goalId: goalId, amount: 400000, sourceWalletId: 1);
      return (await txs.getTransactionsByLedger('daily'))
          .singleWhere((t) => t.goalId == goalId);
    }

    testWidgets('Hapus target wajib memilih ke mana duitnya', (tester) async {
      await fundedGoalDeposit();
      await pumpScreen(tester, const GoalsLedgerScreen());

      await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
      await tester.pumpAndSettle();
      expect(find.textContaining('masih berisi Rp 400.000'), findsOneWidget);

      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      expect(await goals.getAllSavingGoals(), hasLength(1));

      await tester.tap(find.text('Pindahkan ke Duit Utama'));
      await tester.pump();
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      expect(await goals.getAllSavingGoals(), isEmpty);
      expect(await txs.calculateLedgerBalance('daily'), 0);
      expect(find.text('Belum Ada Pencapaian'), findsOneWidget);
    });

    testWidgets('Tenggat yang sudah lewat bisa dibuka dan dikosongkan',
        (tester) async {
      final goalId = await addGoal();
      await (db.update(db.savingGoals)..where((g) => g.id.equals(goalId)))
          .write(SavingGoalsCompanion(
        deadline: Value(DateTime(now.year - 3, 1, 15)),
        note: const Value('Catatan lama'),
        currentAmount: const Value(5000),
      ));
      await pumpScreen(tester, const GoalsLedgerScreen());
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.calendar_month_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.clear_rounded));
      await tester.enterText(
          find.widgetWithText(TextField, 'Catatan lama'), '');
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();

      final goal = (await goals.getSavingGoalById(goalId))!;
      expect(goal.deadline, isNull);
      expect(goal.note, isNull);
      expect(goal.currentAmount, 5000);
    });

    testWidgets('Ketukan ganda pada Simpan hanya mencatat sekali',
        (tester) async {
      final slow =
          _SlowTransactions(db, walletRepository: DriftWalletRepository(db));
      await pumpScreen(
        tester,
        const AddTransactionScreen(initialType: 'daily'),
        overrides: [transactionRepositoryProvider.overrideWithValue(slow)],
      );

      await tester.enterText(find.byType(TextField).first, '15000');
      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pump(const Duration(milliseconds: 50));
      slow.gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('Layar awal'), findsOneWidget);
      expect((await txs.getAllTransactions()).map((t) => t.amount), [15000]);
    });

    testWidgets('Gagal menyimpan memberi tahu dan isian tidak hilang',
        (tester) async {
      final failing =
          _SlowTransactions(db, walletRepository: DriftWalletRepository(db))
            ..isFailing = true;
      await pumpScreen(
        tester,
        const AddTransactionScreen(initialType: 'daily'),
        overrides: [transactionRepositoryProvider.overrideWithValue(failing)],
      );

      await tester.enterText(find.byType(TextField).first, '15000');
      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pumpAndSettle();
      expect(find.text('Belum Berhasil'), findsOneWidget);
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();
      expect(find.text('15.000'), findsOneWidget);

      failing
        ..isFailing = false
        ..gate.complete();
      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pumpAndSettle();
      expect(await txs.getAllTransactions(), hasLength(1));
    });

    testWidgets('Setoran dari target yang sudah dihapus tidak bisa diubah',
        (tester) async {
      final deposit = await fundedGoalDeposit();
      await txs.closeGoal(goalId: deposit.goalId!, returnToWalletId: 1);
      await pumpScreen(tester, AddTransactionScreen(transactionToEdit: deposit));

      expect(find.text('Tidak Bisa Diubah'), findsOneWidget);
      expect(find.text('Perbarui Transaksi'), findsNothing);
      await tester.tap(find.text('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Layar awal'), findsOneWidget);
    });

    testWidgets('Duit yang keluar dari target tidak bisa diubah',
        (tester) async {
      final deposit = await fundedGoalDeposit();
      await txs.closeGoal(goalId: deposit.goalId!, returnToWalletId: 2);
      for (final tx in await txs.getAllTransactions()) {
        if (tx.goalId != null) continue;
        await pumpScreen(tester, AddTransactionScreen(transactionToEdit: tx));
        expect(find.text('Tidak Bisa Diubah'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('Tanggal lama di luar rentang kalender tetap bisa dibuka',
        (tester) async {
      final id = await txs.insertTransaction(TransactionItem(
        type: 'expense',
        amount: 5000,
        categoryId: 1,
        walletId: 1,
        date: DateTime(2015, 3, 4),
        createdAt: now,
      ));
      await pumpScreen(
        tester,
        AddTransactionScreen(
            transactionToEdit: (await txs.getTransactionById(id))!),
      );
      await tester.tap(find.text('4 Maret 2015'));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
    });

    testWidgets('Dialog hapus menyebut dampaknya pada setiap Duit',
        (tester) async {
      await fundedGoalDeposit();
      await pumpScreen(tester, const HistoryScreen());

      await tester.tap(find.byTooltip('Hapus Transaksi').first);
      await tester.pumpAndSettle();
      expect(
        find.text('Saldo Duit Utama akan bertambah Rp 400.000.\n'
            'Duit terkumpul di target "Laptop" akan berkurang Rp 400.000.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Hapus').last);
      await tester.pumpAndSettle();
      expect(await txs.getAllTransactions(), isEmpty);
      await tester.pump(const Duration(seconds: 3));
    });

    // Jalankan juga dengan --dart-define=VERSI_UJI=true
    testWidgets('Peringatan versi uji hanya muncul di versi uji',
        (tester) async {
      await pumpScreen(tester, const HomeScreen());
      expect(
        find.textContaining('Ini versi uji'),
        AppConstants.isTestBuild ? findsOneWidget : findsNothing,
      );
    });

    testWidgets('Riwayat Semua Duit tidak menghitung setoran target',
        (tester) async {
      await addTx(1000000);
      await fundedGoalDeposit();
      await pumpScreen(tester, const HistoryScreen());

      // Ringkasan periode dan subtotal hari ini
      expect(find.text('+ Rp 1.000.000'), findsNWidgets(3));
      expect(find.text('- Rp 0'), findsOneWidget);
    });
  });
}
