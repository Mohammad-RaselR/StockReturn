import '../core/database/database_helper.dart';
import '../core/utils/app_exceptions.dart';
import '../models/claim.dart';
import '../models/return_model.dart';
import 'inventory_service.dart';

class ClaimService {
  ClaimService({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  Future<List<Claim>> getClaims({
    String? query,
    int? supplierId,
    String? status,
    String? claimType,
    bool pendingOnly = false,
  }) async {
    final db = await _dbHelper.database;
    final conditions = <String>[];
    final args = <Object?>[];

    final trimmed = (query ?? '').trim();
    if (trimmed.isNotEmpty) {
      final like = '%$trimmed%';
      conditions.add('''
        (c.claim_code LIKE ? OR r.return_code LIKE ? OR s.name LIKE ? OR s.company_name LIKE ?
         OR EXISTS (
           SELECT 1 FROM return_items ri
           INNER JOIN products pr ON pr.id = ri.product_id
           WHERE ri.return_id = r.id AND (pr.name_en LIKE ? OR pr.name_bn LIKE ?)
         ))
      ''');
      args.addAll(List.filled(6, like));
    }
    if (supplierId != null) {
      conditions.add('c.supplier_id = ?');
      args.add(supplierId);
    }
    if (status != null && status.isNotEmpty) {
      conditions.add('c.status = ?');
      args.add(status);
    }
    if (claimType != null && claimType.isNotEmpty) {
      conditions.add('c.claim_type = ?');
      args.add(claimType);
    }
    if (pendingOnly) {
      conditions.add(
        "c.status NOT IN ('fully_resolved', 'rejected', 'cancelled')",
      );
    }

    final whereClause = conditions.isEmpty
        ? ''
        : 'WHERE ${conditions.join(' AND ')}';

    final rows = await db.rawQuery('''
      SELECT c.*,
        s.name AS supplier_name,
        r.return_code,
        r.return_date,
        r.return_reason,
        (SELECT GROUP_CONCAT(pr.name_en, ', ')
         FROM return_items ri
         INNER JOIN products pr ON pr.id = ri.product_id
         WHERE ri.return_id = r.id) AS product_summary_en,
        (SELECT GROUP_CONCAT(COALESCE(NULLIF(pr.name_bn, ''), pr.name_en), ', ')
         FROM return_items ri
         INNER JOIN products pr ON pr.id = ri.product_id
         WHERE ri.return_id = r.id) AS product_summary_bn
      FROM claims c
      INNER JOIN suppliers s ON s.id = c.supplier_id
      INNER JOIN returns r ON r.id = c.return_id
      $whereClause
      ORDER BY r.return_date DESC, c.id DESC
    ''', args);

    return rows.map((r) => Claim.fromMap(r)).toList();
  }

  Future<Claim?> getClaimById(int claimId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      '''
      SELECT c.*,
        s.name AS supplier_name,
        r.return_code,
        r.return_date,
        r.return_reason,
        (SELECT GROUP_CONCAT(pr.name_en, ', ')
         FROM return_items ri
         INNER JOIN products pr ON pr.id = ri.product_id
         WHERE ri.return_id = r.id) AS product_summary_en,
        (SELECT GROUP_CONCAT(COALESCE(NULLIF(pr.name_bn, ''), pr.name_en), ', ')
         FROM return_items ri
         INNER JOIN products pr ON pr.id = ri.product_id
         WHERE ri.return_id = r.id) AS product_summary_bn
      FROM claims c
      INNER JOIN suppliers s ON s.id = c.supplier_id
      INNER JOIN returns r ON r.id = c.return_id
      WHERE c.id = ?
      LIMIT 1
    ''',
      [claimId],
    );
    if (rows.isEmpty) return null;

    final resRows = await db.query(
      'claim_resolutions',
      where: 'claim_id = ?',
      whereArgs: [claimId],
      orderBy: 'resolution_date DESC, id DESC',
    );
    return Claim.fromMap(
      rows.first,
      resolutions: resRows.map(ClaimResolution.fromMap).toList(),
    );
  }

  Future<List<ReturnItem>> getReturnItemsForClaim(int claimId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      '''
      SELECT ri.*, pr.name_en AS product_name_en, pr.name_bn AS product_name_bn, pr.unit
      FROM return_items ri
      INNER JOIN claims c ON c.return_id = ri.return_id
      INNER JOIN products pr ON pr.id = ri.product_id
      WHERE c.id = ?
      ORDER BY ri.id ASC
    ''',
      [claimId],
    );
    return rows.map(ReturnItem.fromMap).toList();
  }

  Future<void> updateClaimDetails({
    required int claimId,
    String? status,
    String? claimType,
    String? notes,
  }) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final updates = <String, Object?>{'updated_at': now};
    if (status != null) updates['status'] = status;
    if (claimType != null) updates['claim_type'] = claimType;
    if (notes != null) updates['notes'] = notes;

    await db.transaction((txn) async {
      await txn.update(
        'claims',
        updates,
        where: 'id = ?',
        whereArgs: [claimId],
      );
      if (claimType != null) {
        final claimRow = await txn.query(
          'claims',
          columns: ['return_id'],
          where: 'id = ?',
          whereArgs: [claimId],
          limit: 1,
        );
        if (claimRow.isNotEmpty) {
          await txn.update(
            'returns',
            {'claim_type': claimType, 'updated_at': now},
            where: 'id = ?',
            whereArgs: [claimRow.first['return_id']],
          );
        }
      }
    });
  }

  Future<void> recordRefund({
    required int claimId,
    required int amountPoisha,
    required String refundDate,
    required String paymentMethod,
    String? referenceNumber,
    String? notes,
  }) async {
    if (amountPoisha <= 0) {
      throw const BusinessRuleException('err_positive_num');
    }

    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'claims',
        where: 'id = ?',
        whereArgs: [claimId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const BusinessRuleException('err_required', 'Claim not found');
      }
      final claim = Claim.fromMap(rows.first);
      if (claim.status == 'rejected' || claim.status == 'cancelled') {
        throw const BusinessRuleException(
          'err_delete_linked',
          'Claim is closed',
        );
      }
      if (amountPoisha > claim.outstandingAmountPoisha) {
        throw const BusinessRuleException('err_refund_exceeds');
      }

      final now = DateTime.now().toIso8601String();
      await txn.insert('claim_resolutions', {
        'claim_id': claimId,
        'resolution_type': 'refund',
        'resolution_date': refundDate,
        'amount_poisha': amountPoisha,
        'quantity': 0,
        'payment_method': paymentMethod,
        'reference_number': referenceNumber,
        'notes': notes,
        'created_at': now,
      });

      final newResolved = claim.resolvedAmountPoisha + amountPoisha;
      final newStatus = newResolved >= claim.expectedAmountPoisha
          ? 'fully_resolved'
          : 'partially_resolved';

      await txn.update(
        'claims',
        {
          'claim_type': claim.claimType == 'pending_decision'
              ? 'cash_refund'
              : claim.claimType,
          'resolved_amount_poisha': newResolved,
          'status': newStatus,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [claimId],
      );
    });
  }

  /// Records physical replacement goods received from supplier and increases stock.
  /// [productQuantities] maps productId -> qty received; if omitted, uses the
  /// single returned item or distributes across items proportionally.
  Future<void> recordReplacement({
    required int claimId,
    required double quantityReceived,
    required String dateReceived,
    Map<int, double>? productQuantities,
    String? notes,
  }) async {
    if (quantityReceived <= 0) {
      throw const BusinessRuleException('err_positive_num');
    }

    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'claims',
        where: 'id = ?',
        whereArgs: [claimId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const BusinessRuleException('err_required', 'Claim not found');
      }
      final claim = Claim.fromMap(rows.first);
      if (claim.status == 'rejected' || claim.status == 'cancelled') {
        throw const BusinessRuleException(
          'err_delete_linked',
          'Claim is closed',
        );
      }
      if (quantityReceived > claim.outstandingQty + 0.0001) {
        throw const BusinessRuleException('err_replacement_exceeds');
      }

      final returnItems = await txn.query(
        'return_items',
        where: 'return_id = ?',
        whereArgs: [claim.returnId],
      );
      if (returnItems.isEmpty) {
        throw const BusinessRuleException('err_required', 'No return items');
      }

      final allocation = <int, double>{};
      if (productQuantities != null && productQuantities.isNotEmpty) {
        double sum = 0;
        for (final entry in productQuantities.entries) {
          if (entry.value > 0) {
            allocation[entry.key] = (allocation[entry.key] ?? 0) + entry.value;
            sum += entry.value;
          }
        }
        if ((sum - quantityReceived).abs() > 0.001) {
          throw const BusinessRuleException(
            'err_replacement_exceeds',
            'Allocated item quantities must equal total received quantity',
          );
        }
      } else if (returnItems.length == 1) {
        final pid = returnItems.first['product_id'] as int;
        allocation[pid] = quantityReceived;
      } else {
        // Proportional split fallback
        final totalReturnQty = returnItems.fold<double>(
          0,
          (s, r) => s + (r['return_qty'] as num).toDouble(),
        );
        double assigned = 0;
        for (int i = 0; i < returnItems.length; i++) {
          final pid = returnItems[i]['product_id'] as int;
          final rQty = (returnItems[i]['return_qty'] as num).toDouble();
          final part = (i == returnItems.length - 1)
              ? (quantityReceived - assigned)
              : (quantityReceived * rQty / totalReturnQty);
          assigned += part;
          if (part > 0.0001) {
            allocation[pid] = (allocation[pid] ?? 0) + part;
          }
        }
      }

      final now = DateTime.now().toIso8601String();
      await txn.insert('claim_resolutions', {
        'claim_id': claimId,
        'resolution_type': 'replacement',
        'resolution_date': dateReceived,
        'amount_poisha': 0,
        'quantity': quantityReceived,
        'payment_method': null,
        'reference_number': null,
        'notes': notes,
        'created_at': now,
      });

      for (final entry in allocation.entries) {
        await InventoryService.applyStockDelta(
          txn,
          productId: entry.key,
          delta: entry.value,
          movementType: 'replacement_in',
          referenceType: 'claim_replacement',
          referenceId: claimId,
          reason: 'Replacement for ${claim.claimCode}',
          notes: notes,
          movementDate: dateReceived,
        );
      }

      final newResolvedQty = claim.resolvedQty + quantityReceived;
      final newStatus = (newResolvedQty + 0.0001 >= claim.expectedQty)
          ? 'fully_resolved'
          : 'partially_resolved';

      await txn.update(
        'claims',
        {
          'claim_type': claim.claimType == 'pending_decision'
              ? 'product_replacement'
              : claim.claimType,
          'resolved_qty': newResolvedQty,
          'status': newStatus,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [claimId],
      );
    });
  }

  Future<void> recordCreditAdjustment({
    required int claimId,
    required int amountPoisha,
    required String adjustmentDate,
    int? relatedPurchaseId,
    String? referenceNumber,
    String? notes,
  }) async {
    if (amountPoisha <= 0) {
      throw const BusinessRuleException('err_positive_num');
    }

    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'claims',
        where: 'id = ?',
        whereArgs: [claimId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const BusinessRuleException('err_required', 'Claim not found');
      }
      final claim = Claim.fromMap(rows.first);
      if (claim.status == 'rejected' || claim.status == 'cancelled') {
        throw const BusinessRuleException(
          'err_delete_linked',
          'Claim is closed',
        );
      }
      if (amountPoisha > claim.outstandingAmountPoisha) {
        throw const BusinessRuleException('err_credit_exceeds');
      }

      if (relatedPurchaseId != null) {
        final pRows = await txn.rawQuery(
          '''
          SELECT pu.supplier_id, pu.total_amount_poisha,
            COALESCE((SELECT SUM(pp.amount_poisha) FROM purchase_payments pp WHERE pp.purchase_id = pu.id), 0) AS paid,
            COALESCE((SELECT SUM(sca.amount_poisha) FROM supplier_credit_adjustments sca WHERE sca.related_purchase_id = pu.id), 0) AS credit_adj
          FROM purchases pu
          WHERE pu.id = ?
        ''',
          [relatedPurchaseId],
        );
        if (pRows.isEmpty ||
            (pRows.first['supplier_id'] as int) != claim.supplierId) {
          throw const BusinessRuleException(
            'err_delete_linked',
            'Invalid related purchase',
          );
        }
        final outstandingPurchase =
            (pRows.first['total_amount_poisha'] as int) -
            (pRows.first['paid'] as int) -
            (pRows.first['credit_adj'] as int);
        if (amountPoisha > outstandingPurchase) {
          throw const BusinessRuleException(
            'err_credit_exceeds',
            'Credit exceeds purchase outstanding payable',
          );
        }
      }

      final now = DateTime.now().toIso8601String();
      await txn.insert('claim_resolutions', {
        'claim_id': claimId,
        'resolution_type': 'credit_adjustment',
        'resolution_date': adjustmentDate,
        'amount_poisha': amountPoisha,
        'quantity': 0,
        'payment_method': null,
        'reference_number': referenceNumber,
        'notes': notes,
        'created_at': now,
      });

      await txn.insert('supplier_credit_adjustments', {
        'supplier_id': claim.supplierId,
        'claim_id': claimId,
        'related_purchase_id': relatedPurchaseId,
        'adjustment_date': adjustmentDate,
        'amount_poisha': amountPoisha,
        'reference_number': referenceNumber,
        'notes': notes,
        'created_at': now,
      });

      final newResolved = claim.resolvedAmountPoisha + amountPoisha;
      final newStatus = newResolved >= claim.expectedAmountPoisha
          ? 'fully_resolved'
          : 'partially_resolved';

      await txn.update(
        'claims',
        {
          'claim_type': claim.claimType == 'pending_decision'
              ? 'credit_adjustment'
              : claim.claimType,
          'resolved_amount_poisha': newResolved,
          'status': newStatus,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [claimId],
      );
    });
  }
}
