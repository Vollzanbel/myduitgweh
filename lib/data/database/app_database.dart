import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import '../../core/constants/category_constants.dart';
import '../models/category_model.dart';
import 'category_repair.dart';
import 'tables.dart';
import 'initial_data.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Wallets, Categories, Transactions, SavingGoals])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  @override
  int get schemaVersion => 8;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await _seedInitialData();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        // Migrasi Tahap 10: reset dan re-create database untuk 4 jenis catatan
        for (final table in allTables) {
          await m.deleteTable(table.actualTableName);
        }
        await m.createAll();
        await _seedInitialData();
      }
      if (from < 3) {
        // Tahap 13: Kosongkan data contoh pencapaian lama jika ada
        await delete(savingGoals).go();
      }
      if (from < 4) {
        // Tahap 14: Ganti nama merek menjadi nama generik di database
        await customStatement(
          "UPDATE wallets SET name = 'Bank' WHERE name LIKE '%BCA%' OR name LIKE '%Mandiri%' OR name LIKE '%BRI%' OR name LIKE '%BNI%'",
        );
        await customStatement(
          "UPDATE wallets SET name = 'E-Wallet' WHERE name LIKE '%GoPay%' OR name LIKE '%OVO%' OR name LIKE '%Dana%'",
        );
      }
      if (from < 5) {
        // Tahap 15: Tambah kolom currentAmount dan note di savingGoals, transferPartnerId di transactions
        await m.addColumn(savingGoals, savingGoals.currentAmount);
        await m.addColumn(savingGoals, savingGoals.note);
        await m.addColumn(transactions, transactions.transferPartnerId);

        // Migrasi nama dompet bawaan "Uang Harian" -> "Uang Utama" jika belum diubah
        await customStatement(
          "UPDATE wallets SET name = 'Uang Utama' WHERE name = 'Uang Harian'",
        );
      }
      if (from < 6) {
        // Tahap 16: Hilangkan konsep akun. Gabungkan banyak dompet per ledger ke tepat satu dompet internal.
        final ledgers = ['daily', 'balance', 'saving'];
        for (final ledger in ledgers) {
          final ledgerWallets = await (select(wallets)..where((w) => w.ledger.equals(ledger))).get();
          if (ledgerWallets.isEmpty) {
            String name = ledger == 'daily' ? 'Uang Utama' : (ledger == 'balance' ? 'Duit Saldo' : 'Duit Tabungan');
            await into(wallets).insert(
              WalletsCompanion.insert(
                name: name,
                type: ledger,
                ledger: Value(ledger),
                initialBalance: const Value(0),
                createdAt: Value(DateTime.now()),
              ),
            );
          } else if (ledgerWallets.length > 1) {
            final primaryWallet = ledgerWallets.first;
            final otherWallets = ledgerWallets.sublist(1);
            final otherIds = otherWallets.map((w) => w.id).toList();

            // 1. Jumlahkan saldo awal semua akun lama ke dompet internal
            int totalInitial = primaryWallet.initialBalance;
            for (final other in otherWallets) {
              totalInitial += other.initialBalance;
            }

            String primaryName = primaryWallet.name;
            if (ledger == 'balance' && (primaryName == 'Tunai' || primaryName == 'Bank' || primaryName == 'E-Wallet')) {
              primaryName = 'Duit Saldo';
            } else if (ledger == 'saving' && primaryName == 'Tabungan Utama') {
              primaryName = 'Duit Tabungan';
            }

            await (update(wallets)..where((w) => w.id.equals(primaryWallet.id))).write(
              WalletsCompanion(
                name: Value(primaryName),
                initialBalance: Value(totalInitial),
              ),
            );

            // 2. Arahkan semua transaksi dari akun-akun lain ke dompet internal
            for (final otherId in otherIds) {
              await (update(transactions)..where((t) => t.walletId.equals(otherId))).write(
                TransactionsCompanion(walletId: Value(primaryWallet.id)),
              );
              // 3. Hapus akun berlebih
              await (delete(wallets)..where((w) => w.id.equals(otherId))).go();
            }
          }
        }

        // Pastikan kategori standar Saldo & Tabungan ada
        final existingCats = await select(categories).get();
        final existingNames = existingCats.map((c) => '${c.ledger}_${c.type}_${c.name.toLowerCase()}').toSet();
        for (final c in InitialData.defaultCategories) {
          final key = '${c.ledger}_${c.type}_${c.name.toLowerCase()}';
          if (!existingNames.contains(key)) {
            await into(categories).insert(
              CategoriesCompanion.insert(
                name: c.name,
                icon: c.icon,
                colorHex: c.colorHex,
                type: c.type,
                ledger: Value(c.ledger),
              ),
            );
          }
        }
      }
      if (from < 7) {
        // Tahap 18: Pulihkan pemisahan kategori per Duit, kembalikan warna & ikon ke tabel terpusat,
        // alihkan transaksi dari kategori duplikat secara aman, dan berikan fallback warna cerah untuk kustom.
        // 1. Identifikasi dan perbaiki kategori standar yang salah ledger atau duplikat
        for (final def in CategoryConstants.allDefaultCategories) {
          await _normalizeDefaultCategory(def);
        }
        // 2. Beri warna fallback cerah untuk kategori kustom yang belum berwarna / abu-abu mati
        final remainingCats = await select(categories).get();
        for (final cat in remainingCats) {
          final isLainnya = cat.name.toLowerCase() == 'lainnya';
          if (!isLainnya && (cat.colorHex.isEmpty || cat.colorHex == '#6B7280' || cat.colorHex == '#B2BEC3')) {
            final fallbackColor = CategoryConstants.getFallbackColorHex(cat.name, id: cat.id);
            await (update(categories)..where((c) => c.id.equals(cat.id))).write(
              CategoriesCompanion(colorHex: Value(fallbackColor)),
            );
          }
        }
      }
      if (from < 8) {
        // v1.1.1: Pulihkan kategori "Lainnya" & "Gaji" yang terhapus oleh migrasi v7 versi lama
        await _restoreLostDefaultCategories();
      }
    },
  );

  static CategoryItem _toCategoryItem(Category c) => CategoryItem(
        id: c.id,
        name: c.name,
        icon: c.icon,
        colorHex: c.colorHex,
        type: c.type,
        ledger: c.ledger,
      );

  /// Memastikan satu kategori bawaan ada di Duit yang benar tanpa menyentuh
  /// kategori buatan pengguna maupun kategori bernama sama milik Duit lain.
  Future<void> _normalizeDefaultCategory(CategoryDefinition def) async {
    // Dibaca ulang setiap kali agar tidak memakai baris yang sudah dihapus
    final sameName = (await select(categories).get())
        .where((c) =>
            c.name.toLowerCase() == def.name.toLowerCase() &&
            c.type == def.type)
        .toList();
    bool isBuiltIn(Category c) =>
        c.icon != CategoryRepair.customCategoryIcon;

    final inLedger = sameName.where((c) => c.ledger == def.ledger).toList();
    // Nama yang hanya dimiliki satu Duit: baris bawaan di Duit lain pasti salah label
    final mislabeled = CategoryRepair.isSharedAcrossLedgers(def)
        ? <Category>[]
        : sameName
            .where((c) => c.ledger != def.ledger && isBuiltIn(c))
            .toList();
    final builtIns = [...inLedger.where(isBuiltIn), ...mislabeled];

    if (builtIns.isEmpty) {
      if (inLedger.isEmpty) {
        await into(categories).insert(
          CategoriesCompanion.insert(
            name: def.name,
            icon: def.icon,
            colorHex: def.colorHex,
            type: def.type,
            ledger: Value(def.ledger),
          ),
        );
      }
      return;
    }

    final primary = builtIns.first;
    await (update(categories)..where((c) => c.id.equals(primary.id))).write(
      CategoriesCompanion(
        ledger: Value(def.ledger),
        icon: Value(def.icon),
        colorHex: Value(def.colorHex),
      ),
    );

    for (final duplicate in builtIns.skip(1)) {
      await (update(transactions)
            ..where((t) => t.categoryId.equals(duplicate.id)))
          .write(TransactionsCompanion(categoryId: Value(primary.id)));
      await (delete(categories)..where((c) => c.id.equals(duplicate.id))).go();
    }
  }

  /// Menambahkan kembali kategori bawaan yang hilang dan mengarahkan transaksi
  /// yang kategorinya sudah tidak ada ke pengganti yang sesuai.
  Future<void> _restoreLostDefaultCategories() async {
    final existing =
        (await select(categories).get()).map(_toCategoryItem).toList();
    final existingIds = existing.map((c) => c.id).toSet();
    // Dicatat sebelum id bawaan dipakai kembali
    final orphans = (await select(transactions).get())
        .where((t) => !existingIds.contains(t.categoryId))
        .toList();

    for (final def in CategoryRepair.missingDefaults(existing)) {
      final newId = await into(categories).insert(
        CategoriesCompanion.insert(
          id: existingIds.contains(def.id)
              ? const Value.absent()
              : Value(def.id),
          name: def.name,
          icon: def.icon,
          colorHex: def.colorHex,
          type: def.type,
          ledger: Value(def.ledger),
        ),
      );
      existingIds.add(newId);
    }

    final repaired =
        (await select(categories).get()).map(_toCategoryItem).toList();
    for (final tx in orphans) {
      final replacement = CategoryRepair.resolveLostCategory(
        repaired,
        lostCategoryId: tx.categoryId,
        type: tx.type,
        ledger: tx.ledger,
      );
      if (replacement?.id != null) {
        await (update(transactions)..where((t) => t.id.equals(tx.id))).write(
          TransactionsCompanion(categoryId: Value(replacement!.id!)),
        );
      }
    }
  }

  Future<void> resetAll() async {
    await delete(transactions).go();
    await delete(savingGoals).go();
    await delete(categories).go();
    await delete(wallets).go();
    await _seedInitialData();
  }

  Future<void> _seedInitialData() async {
    // 1. Masukkan dompet default
    for (final wallet in InitialData.defaultWallets) {
      await into(wallets).insert(
        WalletsCompanion.insert(
          id: Value(wallet.id!),
          name: wallet.name,
          type: wallet.type,
          ledger: Value(wallet.ledger),
          initialBalance: Value(wallet.initialBalance),
          createdAt: Value(wallet.createdAt),
        ),
      );
    }

    // 2. Masukkan kategori default
    for (final cat in InitialData.defaultCategories) {
      await into(categories).insert(
        CategoriesCompanion.insert(
          id: Value(cat.id!),
          name: cat.name,
          icon: cat.icon,
          colorHex: cat.colorHex,
          type: cat.type,
          ledger: Value(cat.ledger),
        ),
      );
    }
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'myduitgweh.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
