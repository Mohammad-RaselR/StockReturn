import '../core/database/database_helper.dart';
import '../core/utils/app_exceptions.dart';
import '../models/supplier.dart';
import 'code_generator.dart';

class SupplierService {
  SupplierService({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  Future<List<Supplier>> getSuppliers({String? query}) async {
    final db = await _dbHelper.database;
    final trimmed = (query ?? '').trim();
    if (trimmed.isEmpty) {
      final rows = await db.query(
        'suppliers',
        orderBy: 'name COLLATE NOCASE ASC',
      );
      return rows.map(Supplier.fromMap).toList();
    }

    final like = '%$trimmed%';
    final rows = await db.query(
      'suppliers',
      where: '''
        name LIKE ? OR company_name LIKE ? OR phone LIKE ? OR alt_phone LIKE ?
        OR address LIKE ? OR district LIKE ? OR upazila LIKE ? OR market_location LIKE ?
        OR supplier_code LIKE ?
      ''',
      whereArgs: List.filled(9, like),
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(Supplier.fromMap).toList();
  }

  Future<Supplier?> getSupplierById(int id) async {
    final db = await _dbHelper.database;
    final rows = await db.query('suppliers', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Supplier.fromMap(rows.first);
  }

  Future<int> createSupplier(Supplier supplier) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final code = supplier.supplierCode.isNotEmpty
        ? supplier.supplierCode
        : await CodeGenerator.nextCode(
            db,
            table: 'suppliers',
            column: 'supplier_code',
            prefix: 'SUP',
          );
    final toInsert = supplier.copyWith(
      supplierCode: code,
      createdAt: supplier.createdAt.isNotEmpty ? supplier.createdAt : now,
      updatedAt: now,
    );
    return db.insert('suppliers', toInsert.toMap());
  }

  Future<void> updateSupplier(Supplier supplier) async {
    if (supplier.id == null) {
      throw const BusinessRuleException('err_required', 'Missing supplier ID');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'suppliers',
      supplier.copyWith(updatedAt: now).toMap(),
      where: 'id = ?',
      whereArgs: [supplier.id],
    );
  }

  Future<void> deleteSupplier(int supplierId) async {
    final db = await _dbHelper.database;
    final linked = await db.rawQuery(
      '''
      SELECT
        (SELECT COUNT(*) FROM purchases WHERE supplier_id = ?) +
        (SELECT COUNT(*) FROM returns WHERE supplier_id = ?) +
        (SELECT COUNT(*) FROM purchase_payments WHERE supplier_id = ?) +
        (SELECT COUNT(*) FROM supplier_credit_adjustments WHERE supplier_id = ?) AS cnt
    ''',
      [supplierId, supplierId, supplierId, supplierId],
    );

    final count = (linked.first['cnt'] as int?) ?? 0;
    if (count > 0) {
      throw const BusinessRuleException('err_delete_linked');
    }

    await db.delete('suppliers', where: 'id = ?', whereArgs: [supplierId]);
  }
}
