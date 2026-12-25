import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../database/data_repair.dart';
import '../database/row_mapping.dart';
import '../models/wallet_model.dart';
import 'wallet_repository.dart';

class DriftWalletRepository implements WalletRepository {
  final AppDatabase db;

  DriftWalletRepository(this.db);

  @override
  Future<int> insertWallet(WalletItem wallet) async {
    return await db.into(db.wallets).insert(wallet.toCompanion());
  }

  @override
  Future<bool> updateWallet(WalletItem wallet) async {
    if (wallet.id == null) return false;
    final count = await (db.update(db.wallets)
          ..where((t) => t.id.equals(wallet.id!)))
        .write(
      WalletsCompanion(
        name: Value(wallet.name),
        type: Value(wallet.type),
        ledger: Value(wallet.ledger),
        initialBalance: Value(wallet.initialBalance),
      ),
    );
    return count > 0;
  }

  @override
  Future<int> deleteWallet(int id) async {
    return await (db.delete(db.wallets)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<WalletItem?> getWalletById(int id) async {
    final row = await (db.select(db.wallets)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row?.toItem();
  }

  @override
  Future<List<WalletItem>> getAllWallets() async {
    final rows = await db.select(db.wallets).get();
    return rows.map((w) => w.toItem()).toList();
  }

  @override
  Stream<List<WalletItem>> watchAllWallets() {
    return db
        .select(db.wallets)
        .watch()
        .map((rows) => rows.map((w) => w.toItem()).toList());
  }

  @override
  Future<List<WalletItem>> getWalletsByLedger(String ledger) async {
    final rows = await (db.select(db.wallets)
          ..where((t) => t.ledger.equals(ledger)))
        .get();
    return rows.map((w) => w.toItem()).toList();
  }

  @override
  Stream<List<WalletItem>> watchWalletsByLedger(String ledger) {
    return (db.select(db.wallets)..where((t) => t.ledger.equals(ledger)))
        .watch()
        .map((rows) => rows.map((w) => w.toItem()).toList());
  }

  @override
  Future<WalletItem> getOrCreateInternalWallet(String ledger) async {
    final list = await getWalletsByLedger(ledger);
    if (list.isNotEmpty) return list.first;

    final id = await insertWallet(
      WalletItem(
        name: DataRepair.internalWalletName(ledger),
        type: ledger,
        ledger: ledger,
        initialBalance: 0,
        createdAt: DateTime.now(),
      ),
    );
    return (await getWalletById(id))!;
  }

  @override
  Future<void> ensureInternalWallets() async {
    for (final l in DataRepair.internalLedgers) {
      await getOrCreateInternalWallet(l);
    }
  }
}
