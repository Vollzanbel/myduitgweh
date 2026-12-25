import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../database/row_mapping.dart';
import '../models/category_model.dart';
import 'category_repository.dart';

class DriftCategoryRepository implements CategoryRepository {
  final AppDatabase db;

  DriftCategoryRepository(this.db);

  @override
  Future<int> insertCategory(CategoryItem category) async {
    return await db.into(db.categories).insert(category.toCompanion());
  }

  @override
  Future<bool> updateCategory(CategoryItem category) async {
    if (category.id == null) return false;
    final count = await (db.update(db.categories)
          ..where((t) => t.id.equals(category.id!)))
        .write(
      CategoriesCompanion(
        name: Value(category.name),
        icon: Value(category.icon),
        colorHex: Value(category.colorHex),
        type: Value(category.type),
        ledger: Value(category.ledger),
      ),
    );
    return count > 0;
  }

  @override
  Future<int> deleteCategory(int id) async {
    return await (db.delete(db.categories)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<CategoryItem?> getCategoryById(int id) async {
    final row = await (db.select(db.categories)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row?.toItem();
  }

  @override
  Future<List<CategoryItem>> getAllCategories() async {
    final rows = await db.select(db.categories).get();
    return rows.map((c) => c.toItem()).toList();
  }

  @override
  Stream<List<CategoryItem>> watchAllCategories() {
    return db
        .select(db.categories)
        .watch()
        .map((rows) => rows.map((c) => c.toItem()).toList());
  }

  @override
  Future<List<CategoryItem>> getCategoriesByLedger(String ledger,
      {String? type}) async {
    final query = db.select(db.categories)
      ..where((t) => t.ledger.equals(ledger));
    if (type != null) {
      query.where((t) => t.type.equals(type));
    }
    final rows = await query.get();
    return rows.map((c) => c.toItem()).toList();
  }

  @override
  Stream<List<CategoryItem>> watchCategoriesByLedger(String ledger,
      {String? type}) {
    final query = db.select(db.categories)
      ..where((t) => t.ledger.equals(ledger));
    if (type != null) {
      query.where((t) => t.type.equals(type));
    }
    return query.watch().map((rows) => rows.map((c) => c.toItem()).toList());
  }

  @override
  Stream<List<CategoryItem>> watchCategoriesByType(String type) {
    return (db.select(db.categories)..where((t) => t.type.equals(type)))
        .watch()
        .map((rows) => rows.map((c) => c.toItem()).toList());
  }

  @override
  Future<List<CategoryItem>> getCategoriesByType(String type) async {
    final rows = await (db.select(db.categories)..where((t) => t.type.equals(type))).get();
    return rows.map((c) => c.toItem()).toList();
  }
}
