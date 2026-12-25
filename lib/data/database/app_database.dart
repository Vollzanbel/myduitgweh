import 'dart:io';
import 'dart:math' show max;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/finance_data.dart';
import 'data_repair.dart';
import 'initial_data.dart';
import 'row_mapping.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Wallets, Categories, Transactions, SavingGoals])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  /// Membuka berkas database di isolate terpisah agar layar tidak tersendat.
  ///
  /// Jika berkasnya dari versi lama, salinan utuhnya disimpan dulu ke folder
  /// [copiesPath] sebelum struktur datanya diperbarui.
  AppDatabase.fromFile(File file, {required String copiesPath})
      : super(_openFile(file, copiesPath));

  static const int latestSchemaVersion = 8;

  /// Nama berkas database di folder dokumen aplikasi.
  static const String fileName = 'myduitgweh.sqlite';

  /// Folder salinan otomatis di folder dokumen aplikasi.
  static const String copiesFolder = 'salinan_otomatis';

  @override
  int get schemaVersion => latestSchemaVersion;

  // Pembuatan dan pembaruan berjalan dalam satu transaksi bersama nomor
  // versinya: jika aplikasi tertutup di tengah jalan, data lama tidak berubah.
  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => _inOneTransaction(latestSchemaVersion, () async {
          await m.createAll();
          await _seedInitialData();
        }),
        onUpgrade: (m, from, to) =>
            _inOneTransaction(to, () => _upgrade(m, from)),
      );

  Future<void> _inOneTransaction(int version, Future<void> Function() action) {
    return transaction(() async {
      await action();
      await customStatement('PRAGMA user_version = $version');
    });
  }

  Future<void> _upgrade(Migrator m, int from) async {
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
      await _addColumnIfMissing(m, savingGoals, savingGoals.currentAmount);
      await _addColumnIfMissing(m, savingGoals, savingGoals.note);
      await _addColumnIfMissing(m, transactions, transactions.transferPartnerId);

      // Migrasi nama dompet bawaan "Uang Harian" -> "Uang Utama" jika belum diubah
      await customStatement(
        "UPDATE wallets SET name = 'Uang Utama' WHERE name = 'Uang Harian'",
      );
    }
    if (from < 8) {
      // v1.2.0: satu dompet internal per Duit, kategori bawaan lengkap, dan
      // transaksi menunjuk ke dompet & kategori yang benar
      await _repairExistingData();
    }
  }

  Future<void> _addColumnIfMissing(
    Migrator m,
    TableInfo<Table, dynamic> table,
    GeneratedColumn column,
  ) async {
    final columns =
        await customSelect('PRAGMA table_info(${table.actualTableName})').get();
    if (columns.every((c) => c.read<String>('name') != column.name)) {
      await m.addColumn(table, column);
    }
  }

  /// Menulis hasil [DataRepair], hanya pada baris yang memang berubah.
  Future<void> _repairExistingData() async {
    final before = await readAll();
    final after = DataRepair.repair(before);

    await batch((b) {
      final oldWallets = {for (final w in before.wallets) w.id: w};
      for (final w in after.wallets) {
        if (oldWallets.remove(w.id) != w) {
          b.insert(wallets, w.toCompanion(), mode: InsertMode.insertOrReplace);
        }
      }
      b.deleteWhere(wallets, (t) => t.id.isIn(oldWallets.keys.nonNulls));

      final oldCategories = {for (final c in before.categories) c.id: c};
      for (final c in after.categories) {
        if (oldCategories.remove(c.id) != c) {
          b.insert(categories, c.toCompanion(),
              mode: InsertMode.insertOrReplace);
        }
      }
      b.deleteWhere(categories, (t) => t.id.isIn(oldCategories.keys.nonNulls));

      for (final (i, g) in after.goals.indexed) {
        if (g != before.goals[i]) {
          b.update(savingGoals, SavingGoalsCompanion(walletId: Value(g.walletId)),
              where: (t) => t.id.equals(g.id!));
        }
      }
      for (final (i, tx) in after.transactions.indexed) {
        if (tx != before.transactions[i]) {
          b.update(
            transactions,
            TransactionsCompanion(
              walletId: Value(tx.walletId),
              categoryId: Value(tx.categoryId),
            ),
            where: (t) => t.id.equals(tx.id!),
          );
        }
      }
    });
  }

  /// Membaca seluruh data sekaligus, urut sesuai waktu dicatat.
  Future<FinanceData> readAll() {
    return transaction(() async {
      final wallet = await select(wallets).get();
      final category = await select(categories).get();
      final goal = await select(savingGoals).get();
      final tx = await select(transactions).get();
      return FinanceData(
        wallets: [for (final row in wallet) row.toItem()],
        categories: [for (final row in category) row.toItem()],
        goals: [for (final row in goal) row.toItem()],
        transactions: [for (final row in tx) row.toItem()],
      );
    });
  }

  /// Mengganti seluruh isi database dengan [data].
  ///
  /// Semuanya terjadi dalam satu transaksi dan hasilnya diperiksa sebelum
  /// disimpan. Jika ada langkah yang gagal, data lama tetap utuh.
  Future<void> replaceAll(FinanceData data) {
    return transaction(() async {
      await _deleteAllRows();
      await batch((b) {
        b.insertAll(wallets, data.wallets.map((w) => w.toCompanion()));
        b.insertAll(categories, data.categories.map((c) => c.toCompanion()));
        b.insertAll(savingGoals, data.goals.map((g) => g.toCompanion()));
        b.insertAll(
            transactions, data.transactions.map((t) => t.toCompanion()));
      });

      if ((await readAll()).checksum != data.checksum) {
        throw StateError('jumlah data tersimpan tidak sama dengan cadangan');
      }

      // Transaksi bisa merujuk target atau pasangan yang sudah dihapus. Id itu
      // tidak boleh dipakai lagi oleh data baru.
      await _reserveIds(savingGoals, data.transactions.map((t) => t.goalId));
      await _reserveIds(
        transactions,
        data.transactions.map((t) => t.transferPartnerId),
      );
    });
  }

  Future<void> _reserveIds(TableInfo table, Iterable<int?> ids) async {
    final highest = ids.nonNulls.fold(0, max);
    if (highest == 0) return;
    final name = table.actualTableName;
    await customStatement(
      'INSERT INTO sqlite_sequence (name, seq) SELECT ?1, 0 '
      'WHERE NOT EXISTS (SELECT 1 FROM sqlite_sequence WHERE name = ?1)',
      [name],
    );
    await customStatement(
      'UPDATE sqlite_sequence SET seq = MAX(seq, ?1) WHERE name = ?2',
      [highest, name],
    );
  }

  /// Mengembalikan database ke isi awal seperti baru dipasang.
  Future<void> resetAll() {
    return transaction(() async {
      await _deleteAllRows();
      await _seedInitialData();
    });
  }

  Future<void> _deleteAllRows() async {
    await delete(transactions).go();
    await delete(savingGoals).go();
    await delete(categories).go();
    await delete(wallets).go();
  }

  Future<void> _seedInitialData() async {
    await batch((b) {
      b.insertAll(
          wallets, InitialData.defaultWallets.map((w) => w.toCompanion()));
      b.insertAll(categories,
          InitialData.defaultCategories.map((c) => c.toCompanion()));
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final folder = (await getApplicationDocumentsDirectory()).path;
    return _openFile(
      File(p.join(folder, AppDatabase.fileName)),
      p.join(folder, AppDatabase.copiesFolder),
    );
  });
}

QueryExecutor _openFile(File file, String copiesPath) {
  return NativeDatabase.createInBackground(
    file,
    setup: (database) {
      final version = database.userVersion;
      if (version == 0 || version >= AppDatabase.latestSchemaVersion) return;

      try {
        final target =
            File(p.join(copiesPath, 'sebelum_pembaruan_v$version.sqlite'));
        if (target.existsSync()) return;
        final temp = File('${target.path}.tmp');
        temp.parent.createSync(recursive: true);
        if (temp.existsSync()) temp.deleteSync();
        database.execute('VACUUM INTO ?', [temp.path]);
        temp.renameSync(target.path);
      } catch (_) {
        // Pembaruan tetap aman tanpa salinan ini karena berjalan dalam satu
        // transaksi, jadi kegagalan menyalin tidak boleh mengunci pengguna.
      }
    },
  );
}
