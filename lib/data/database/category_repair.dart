import '../../core/constants/category_constants.dart';
import '../models/category_model.dart';

/// Aturan pemulihan kategori bawaan yang terhapus oleh migrasi schemaVersion 7
/// versi lama (v1.0.2 - v1.1.0).
///
/// Migrasi itu menghapus kategori yang namanya dipakai di lebih dari satu Duit
/// ("Lainnya" dan "Gaji"), sehingga transaksinya menunjuk ke kategori yang
/// sudah tidak ada. Dipakai oleh migrasi database dan pemulihan cadangan.
class CategoryRepair {
  CategoryRepair._();

  /// Ikon yang selalu dipakai kategori buatan pengguna.
  static const String customCategoryIcon = 'star_rounded';

  static const List<CategoryDefinition> _defaults =
      CategoryConstants.allDefaultCategories;

  static bool _matches(CategoryItem c, CategoryDefinition def) =>
      c.name.toLowerCase() == def.name.toLowerCase() &&
      c.type == def.type &&
      c.ledger == def.ledger;

  /// True jika nama + tipe kategori bawaan ini dipakai di lebih dari satu Duit.
  static bool isSharedAcrossLedgers(CategoryDefinition def) => _defaults.any(
        (d) =>
            d.name == def.name && d.type == def.type && d.ledger != def.ledger,
      );

  /// Kategori bawaan yang tidak ditemukan pada [categories].
  static List<CategoryDefinition> missingDefaults(
    Iterable<CategoryItem> categories,
  ) =>
      _defaults
          .where((def) => !categories.any((c) => _matches(c, def)))
          .toList();

  /// Ciri data yang terkena bug migrasi v7: hanya kategori bernama kembar yang
  /// hilang, sementara semua kategori bawaan lainnya lengkap.
  static bool hasLostSharedDefaults(Iterable<CategoryItem> categories) {
    final missing = missingDefaults(categories);
    return missing.isNotEmpty && missing.every(isSharedAcrossLedgers);
  }

  /// Menentukan kategori pengganti untuk transaksi yang kategorinya hilang.
  /// Dicari pada [categories], yang sudah memuat kembali kategori bawaan.
  static CategoryItem? resolveLostCategory(
    Iterable<CategoryItem> categories, {
    required int lostCategoryId,
    required String type,
    required String ledger,
  }) {
    final wasGaji = _defaults.any(
      (d) => d.id == lostCategoryId && d.type == type && d.name == 'Gaji',
    );

    CategoryItem? find(String name, String inLedger) {
      for (final c in categories) {
        if (c.name.toLowerCase() == name.toLowerCase() &&
            c.type == type &&
            c.ledger == inLedger) {
          return c;
        }
      }
      return null;
    }

    return (wasGaji ? find('Gaji', ledger) : null) ??
        find('Lainnya', ledger) ??
        find('Lainnya', 'daily');
  }
}
