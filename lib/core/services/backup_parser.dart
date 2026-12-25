import 'dart:convert';
import 'dart:math' show max;

import '../../data/database/data_repair.dart';
import '../../data/models/finance_data.dart';
import '../../data/models/models.dart';
import '../constants/backup_constants.dart';
import '../constants/category_constants.dart';

/// Berkas cadangan ditolak. [message] siap ditampilkan ke pengguna.
class BackupException implements Exception {
  final String message;

  const BackupException(this.message);

  @override
  String toString() => message;
}

/// Isi berkas cadangan yang sudah dibaca dan dirapikan, siap dipulihkan.
class BackupContents {
  final FinanceData data;
  final Map<String, dynamic> preferences;
  final DateTime? createdAt;
  final String? appVersion;

  /// Alasan untuk setiap baris rusak yang tidak bisa dibaca.
  final List<String> skippedReasons;

  const BackupContents({
    required this.data,
    this.preferences = const {},
    this.createdAt,
    this.appVersion,
    this.skippedReasons = const [],
  });
}

/// Membaca berkas cadangan dari semua versi aplikasi (backupVersion 0 sampai
/// sekarang) tanpa menyentuh database.
///
/// Kolom yang hilang diisi nilai bawaan dan kolom tak dikenal diabaikan. Baris
/// hanya dilewati jika isinya memang tidak bisa diselamatkan.
class BackupParser {
  BackupParser._(this._root)
      : _rows = {
          for (final key in _lists)
            key: _root[key] is List ? _root[key] as List : const [],
        };

  static const _lists = ['wallets', 'categories', 'savingGoals', 'transactions'];
  static const _ledgers = [...DataRepair.internalLedgers, 'goal'];

  final Map<String, dynamic> _root;
  final Map<String, List<dynamic>> _rows;
  final List<String> _skipped = [];

  /// Melempar [BackupException] jika [text] bukan cadangan yang bisa dibaca.
  static BackupContents parse(String text) {
    final Object? root;
    try {
      // Beberapa aplikasi menambahkan penanda BOM saat menyimpan ulang berkas
      root = jsonDecode(text.startsWith('\uFEFF') ? text.substring(1) : text);
    } on FormatException {
      throw const BackupException(BackupConstants.errInvalidBackup);
    }
    if (root is! Map<String, dynamic> ||
        root['appName'] != BackupConstants.appIdentifier) {
      throw const BackupException(BackupConstants.errInvalidBackup);
    }
    final version = _int(root['backupVersion'] ?? root['version']);
    if (version == null) {
      throw const BackupException(BackupConstants.errInvalidBackup);
    }
    if (version > BackupConstants.currentBackupVersion) {
      throw const BackupException(BackupConstants.errNewerVersion);
    }
    return BackupParser._(root)._read();
  }

  BackupContents _read() {
    final wallets = _readRows('wallets', 'Duit', _wallet);
    final ledgerOfWallet = {
      for (final w in wallets) w.id!: DataRepair.ledgerOf(w),
    };
    final data = FinanceData(
      wallets: wallets,
      categories: _readRows('categories', 'Kategori', _category),
      goals: _readRows('savingGoals', 'Target impian', _goal),
      transactions: _readRows(
        'transactions',
        'Transaksi',
        (row, id) => _transaction(row, id, ledgerOfWallet),
      ),
    );
    final preferences = _root['preferences'];
    return BackupContents(
      data: DataRepair.repair(data),
      preferences: preferences is Map<String, dynamic> ? preferences : const {},
      createdAt: _date(_root['createdAt']),
      appVersion: _text(_root['appVersion']),
      skippedReasons: _skipped,
    );
  }

  /// Membaca satu daftar sambil menjaga id tetap unik. Id yang hilang atau
  /// kembar diganti id baru yang belum dirujuk data mana pun.
  List<T> _readRows<T>(
    String key,
    String label,
    T? Function(Map<String, dynamic> row, int id) read,
  ) {
    final rows = _rows[key]!;
    final usedIds = <int>{};
    var nextId = _highestIdFor(key) + 1;
    final result = <T>[];

    for (final (i, row) in rows.indexed) {
      if (row is! Map<String, dynamic>) {
        _skipped.add('$label ke-${i + 1} dilewati: isinya rusak');
        continue;
      }
      final savedId = _int(row['id']);
      final id = savedId != null && savedId > 0 && !usedIds.contains(savedId)
          ? savedId
          : nextId++;
      final item = read(row, id);
      if (item != null) {
        usedIds.add(id);
        result.add(item);
      }
    }
    return result;
  }

  /// Id tertinggi yang tercatat maupun dirujuk oleh data lain.
  int _highestIdFor(String key) {
    const references = {
      'wallets': ['wallet_id', 'walletId'],
      'categories': ['category_id', 'categoryId'],
      'savingGoals': ['goal_id', 'goalId'],
      'transactions': ['transfer_partner_id', 'transferPartnerId'],
    };
    final referring = [
      ..._rows['transactions']!,
      if (key == 'wallets') ..._rows['savingGoals']!,
    ];
    return [
      for (final row in _rows[key]!)
        if (row is Map) _int(row['id']) ?? 0,
      for (final row in referring)
        if (row is Map)
          for (final column in references[key]!) _int(row[column]) ?? 0,
    ].fold(0, max);
  }

  WalletItem? _wallet(Map<String, dynamic> row, int id) {
    final type = _text(row['type']) ?? 'balance';
    return WalletItem(
      id: id,
      name: _name(row['name'], 'Duit $id', 50),
      type: type,
      ledger: _text(row['ledger']) ?? type,
      initialBalance:
          _int(row['initial_balance'] ?? row['initialBalance']) ?? 0,
      createdAt:
          _date(row['created_at'] ?? row['createdAt']) ?? DateTime.now(),
    );
  }

  CategoryItem? _category(Map<String, dynamic> row, int id) {
    final name = _name(row['name'], 'Lainnya', 50);
    return CategoryItem(
      id: id,
      name: name,
      icon: _text(row['icon']) ?? 'category_rounded',
      colorHex: _text(row['color_hex'] ?? row['colorHex']) ??
          CategoryConstants.getFallbackColorHex(name, id: id),
      type: row['type'] == 'income' ? 'income' : 'expense',
      ledger: _text(row['ledger']) ?? 'daily',
    );
  }

  SavingGoalItem? _goal(Map<String, dynamic> row, int id) {
    final name = _name(row['name'], 'Target Impian $id', 100);
    final target = _int(row['target_amount'] ?? row['targetAmount']) ?? 0;
    if (target < 0) {
      _skipped.add(
          "Target impian '$name' dilewati karena nominal target negatif ($target)");
      return null;
    }
    return SavingGoalItem(
      id: id,
      name: name,
      targetAmount: target,
      currentAmount:
          max(0, _int(row['current_amount'] ?? row['currentAmount']) ?? 0),
      deadline: _date(row['deadline'] ?? row['targetDate']),
      icon: _text(row['icon']) ?? 'flag_rounded',
      walletId: _int(row['wallet_id'] ?? row['walletId']) ?? 0,
      note: _note(row['note']),
    );
  }

  TransactionItem? _transaction(
    Map<String, dynamic> row,
    int id,
    Map<int, String> ledgerOfWallet,
  ) {
    TransactionItem? skip(String reason) {
      _skipped.add('Transaksi ID $id dilewati: $reason');
      return null;
    }

    final amount = _int(row['amount']) ?? 0;
    if (amount <= 0) {
      return skip('nominal harus lebih besar dari 0 (ditemukan $amount)');
    }
    final type = _text(row['type']);
    if (!const ['income', 'expense', 'transfer'].contains(type)) {
      return skip("tipe transaksi '$type' tidak dikenal");
    }
    final createdAt = _date(row['created_at'] ?? row['createdAt']);
    final date = _date(row['date']) ?? createdAt;
    if (date == null) return skip('format tanggal tidak valid');

    // Duit menentukan saldo mana yang terpengaruh, jadi transaksi hanya dilewati
    // jika Duit-nya tidak tercatat dan tidak bisa ditebak dari dompetnya
    final walletId = _int(row['wallet_id'] ?? row['walletId']);
    final savedLedger = _text(row['ledger']);
    final ledger = _ledgers.contains(savedLedger)
        ? savedLedger
        : ledgerOfWallet[walletId];
    if (ledger == null) {
      return skip('Duit asalnya (ID: $walletId) tidak ditemukan');
    }

    return TransactionItem(
      id: id,
      type: type == 'income' ? 'income' : 'expense',
      amount: amount,
      categoryId: _int(row['category_id'] ?? row['categoryId']) ?? 0,
      walletId: walletId ?? 0,
      date: date,
      note: _note(row['note']),
      ledger: ledger,
      goalId: _int(row['goal_id'] ?? row['goalId']),
      transferPartnerId:
          _int(row['transfer_partner_id'] ?? row['transferPartnerId']),
      createdAt: createdAt ?? date,
    );
  }

  static int? _int(Object? value) => switch (value) {
        final int v => v,
        final double v when v.isFinite => v.round(),
        final String v => int.tryParse(v.trim()),
        _ => null,
      };

  static String? _text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  static String? _note(Object? value) => value is String ? value : null;

  static DateTime? _date(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toLocal() : null;

  /// Nama yang melebihi batas kolom database dipotong, bukan ditolak.
  static String _name(Object? value, String fallback, int maxLength) {
    final name = _text(value) ?? fallback;
    if (name.length <= maxLength) return name;
    final cut = name.substring(0, maxLength);
    // Jangan menyisakan separuh emoji di ujung nama
    final endsMidEmoji = cut.codeUnitAt(maxLength - 1) & 0xFC00 == 0xD800;
    return endsMidEmoji ? cut.substring(0, maxLength - 1) : cut;
  }
}
