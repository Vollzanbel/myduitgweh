import 'dart:math' show max;

import '../../core/constants/category_constants.dart';
import '../models/finance_data.dart';
import '../models/models.dart';

/// Merapikan data buatan versi lama agar mengikuti aturan versi sekarang.
///
/// Dipakai bersama oleh migrasi database dan pemulihan cadangan, sehingga data
/// lama selalu menghasilkan isi yang sama lewat jalur mana pun. Nominal,
/// tanggal, catatan, dan jumlah transaksi tidak pernah diubah.
class DataRepair {
  DataRepair._();

  /// Duit yang memiliki tepat satu dompet internal.
  static const List<String> internalLedgers = ['daily', 'balance', 'saving'];

  /// Ikon yang selalu dipakai kategori buatan pengguna.
  static const String _customCategoryIcon = 'star_rounded';

  static const List<CategoryDefinition> _defaults =
      CategoryConstants.allDefaultCategories;

  static String internalWalletName(String ledger) => switch (ledger) {
        'daily' => 'Uang Utama',
        'balance' => 'Duit Saldo',
        'saving' => 'Duit Tabungan',
        _ => 'Duit $ledger',
      };

  static FinanceData repair(FinanceData data) {
    final wallets = _mergeWallets(data.wallets);
    final walletIdOf = {for (final w in wallets) w.ledger: w.id!};
    int validWalletId(int id) =>
        walletIdOf.containsValue(id) ? id : walletIdOf['daily']!;

    final (categories, mergedInto) = _normalizeCategories(data.categories);
    // Id bawaan yang baru ditambahkan bisa sama dengan id kategori yang hilang,
    // jadi keberadaan kategori diperiksa terhadap daftar aslinya.
    final originalIds = {for (final c in data.categories) c.id!};
    int validCategoryId(TransactionItem t) {
      if (!originalIds.contains(t.categoryId)) {
        return _replacementFor(t, categories).id!;
      }
      return mergedInto[t.categoryId] ?? t.categoryId;
    }

    return FinanceData(
      wallets: wallets,
      categories: categories,
      goals: [
        for (final g in data.goals)
          g.copyWith(walletId: validWalletId(g.walletId)),
      ],
      transactions: [
        for (final t in data.transactions)
          t.copyWith(
            // Saldo ditampilkan per Duit, jadi dompet mengikuti Duit transaksinya
            walletId: walletIdOf[t.ledger] ?? validWalletId(t.walletId),
            categoryId: validCategoryId(t),
          ),
      ],
    );
  }

  /// Duit pemilik sebuah dompet, termasuk dompet lama yang jenisnya tidak dikenal.
  static String ledgerOf(WalletItem w) => [w.ledger, w.type]
      .firstWhere(internalLedgers.contains, orElse: () => 'balance');

  /// Menyisakan satu dompet internal per Duit. Saldo awal dompet yang dilebur
  /// dijumlahkan, sehingga saldo setiap Duit tetap sama.
  static List<WalletItem> _mergeWallets(List<WalletItem> wallets) {
    final usedIds = {for (final w in wallets) w.id!};
    final result = <WalletItem>[];

    for (final (index, ledger) in internalLedgers.indexed) {
      final own = wallets.where((w) => ledgerOf(w) == ledger).toList();
      if (own.isEmpty) {
        final id = usedIds.contains(index + 1)
            ? usedIds.reduce(max) + 1
            : index + 1;
        usedIds.add(id);
        result.add(WalletItem(
          id: id,
          name: internalWalletName(ledger),
          type: ledger,
          createdAt: DateTime.now(),
        ));
      } else {
        result.add(own.first.copyWith(
          name: own.length > 1 ? internalWalletName(ledger) : null,
          ledger: ledger,
          initialBalance: own.fold<int>(0, (sum, w) => sum + w.initialBalance),
        ));
      }
    }
    return result;
  }

  /// Memastikan setiap kategori bawaan ada tepat satu di Duit yang benar, tanpa
  /// menyentuh kategori buatan pengguna.
  ///
  /// Mengembalikan daftar kategori baru dan peta kategori kembar yang dilebur
  /// (id lama -> id tujuan).
  static (List<CategoryItem>, Map<int, int>) _normalizeCategories(
    List<CategoryItem> categories,
  ) {
    final byId = {for (final c in categories) c.id!: c};
    final standardIds = <int>{};
    final mergedInto = <int, int>{};
    var nextId = [...byId.keys, ..._defaults.map((d) => d.id)].reduce(max) + 1;
    bool isBuiltIn(CategoryItem c) => c.icon != _customCategoryIcon;

    for (final def in _defaults) {
      final sameName = byId.values
          .where((c) =>
              c.name.toLowerCase() == def.name.toLowerCase() &&
              c.type == def.type)
          .toList();
      final inLedger = sameName.where((c) => c.ledger == def.ledger).toList();
      final builtIns = [
        ...inLedger.where(isBuiltIn),
        // Nama yang hanya dimiliki satu Duit: baris bawaan di Duit lain pasti
        // salah label
        if (!_isSharedAcrossLedgers(def))
          ...sameName.where((c) => c.ledger != def.ledger && isBuiltIn(c)),
      ];

      if (builtIns.isNotEmpty) {
        final primary = builtIns.first;
        standardIds.add(primary.id!);
        byId[primary.id!] = primary.copyWith(
          ledger: def.ledger,
          icon: def.icon,
          colorHex: def.colorHex,
        );
        for (final duplicate in builtIns.skip(1)) {
          byId.remove(duplicate.id);
          mergedInto[duplicate.id!] = primary.id!;
        }
      } else if (inLedger.isEmpty) {
        final isFree = !byId.containsKey(def.id) &&
            !mergedInto.containsKey(def.id);
        final id = isFree ? def.id : nextId++;
        standardIds.add(id);
        byId[id] = CategoryItem(
          id: id,
          name: def.name,
          icon: def.icon,
          colorHex: def.colorHex,
          type: def.type,
          ledger: def.ledger,
        );
      }
    }
    // Versi awal menyimpan kategori buatan pengguna dengan warna abu-abu
    for (final c in byId.values.toList()) {
      if (!standardIds.contains(c.id) &&
          const ['', '#6B7280', '#B2BEC3'].contains(c.colorHex)) {
        byId[c.id!] = c.copyWith(
          colorHex: CategoryConstants.getFallbackColorHex(c.name, id: c.id),
        );
      }
    }
    return (byId.values.toList(), mergedInto);
  }

  /// True jika nama + tipe kategori bawaan ini dipakai di lebih dari satu Duit.
  static bool _isSharedAcrossLedgers(CategoryDefinition def) => _defaults.any(
        (d) =>
            d.name == def.name && d.type == def.type && d.ledger != def.ledger,
      );

  /// Pengganti untuk transaksi yang kategorinya sudah tidak ada.
  ///
  /// Migrasi versi 1.0.2 - 1.1.0 menghapus "Lainnya" dan "Gaji" dari semua Duit,
  /// jadi nama aslinya masih bisa dikenali dari id bawaannya.
  static CategoryItem _replacementFor(
    TransactionItem tx,
    List<CategoryItem> categories,
  ) {
    final wasGaji = _defaults.any(
      (d) => d.id == tx.categoryId && d.type == tx.type && d.name == 'Gaji',
    );

    CategoryItem? find(String name, String ledger) {
      for (final c in categories) {
        if (c.name.toLowerCase() == name.toLowerCase() &&
            c.type == tx.type &&
            c.ledger == ledger) {
          return c;
        }
      }
      return null;
    }

    return (wasGaji ? find('Gaji', tx.ledger) : null) ??
        find('Lainnya', tx.ledger) ??
        find('Lainnya', 'daily') ??
        categories.first;
  }
}
