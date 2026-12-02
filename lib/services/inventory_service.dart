import 'package:sqflite/sqflite.dart';

import '../core/database/database_helper.dart';
import '../core/utils/app_exceptions.dart';
import '../models/ledger_and_dashboard.dart';

class InventoryService {
  InventoryService({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  /// Atomically updates product stock and writes an inventory movement record.
  /// Enforces non-negative stock unless explicitly allowed (never in normal ops).
  static Future<double> applyStockDelta(
    Transaction txn, {
    required int productId,
    required double delta,
    required String movementType,
    required String referenceType,
    int? referenceId,
    String? reason,
    String? notes,
    required String movementDate,
  }) async {
    final rows = await txn.query(
      'products',
      columns: ['current_stock', 'name_en'],
      where: 'id = ?',
      whereArgs: [productId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const BusinessRuleException('err_required', 'Product not found');
    }

    final current = (rows.first['current_stock'] as num).toDouble();
    final nextStock = current + delta;

    // Prevent negative stock (allow tiny floating epsilon 1e-6 -> clamp to 0)
    if (nextStock < -0.0001) {
      throw BusinessRuleException(
        'err_return_exceeds_stock',
        '${rows.first['name_en']}: available $current, delta $delta',
      );
    }

    final sanitizedNext = nextStock.abs() < 0.0001 ? 0.0 : nextStock;
    final now = DateTime.now().toIso8601String();

    await txn.update(
      'products',
      {'current_stock': sanitizedNext, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [productId],
    );

    await txn.insert('inventory_movements', {
      'product_id': productId,
      'movement_type': movementType,
      'quantity_delta': delta,
      'balance_after': sanitizedNext,
      'reference_type': referenceType,
      'reference_id': referenceId,
      'reason': reason,
      'notes': notes,
      'movement_date': movementDate,
      'created_at': now,
    });

    return sanitizedNext;
  }

  Future<List<InventoryMovement>> getMovements({
    int? productId,
    int limit = 200,
  }) async {
    final db = await _dbHelper.database;
    final where = productId != null ? 'WHERE m.product_id = ?' : '';
    final args = <Object?>[?productId, limit];
    final rows = await db.rawQuery('''
      SELECT m.*, p.name_en AS product_name_en, p.name_bn AS product_name_bn, p.unit
      FROM inventory_movements m
      INNER JOIN products p ON p.id = m.product_id
      $where
      ORDER BY m.movement_date DESC, m.id DESC
      LIMIT ?
    ''', args);
    return rows.map(InventoryMovement.fromMap).toList();
  }

  Future<double> recordManualAdjustment({
    required int productId,
    required double delta,
    required String reason,
    String? notes,
    required String movementDate,
  }) async {
    if (delta == 0) {
      throw const BusinessRuleException('err_positive_num');
    }
    if (reason.trim().isEmpty) {
      throw const BusinessRuleException('err_required');
    }
    final db = await _dbHelper.database;
    return db.transaction((txn) async {
      return applyStockDelta(
        txn,
        productId: productId,
        delta: delta,
        movementType: delta > 0 ? 'adjustment_in' : 'adjustment_out',
        referenceType: 'manual_adjustment',
        reason: reason.trim(),
        notes: notes?.trim(),
        movementDate: movementDate,
      );
    });
  }
}
