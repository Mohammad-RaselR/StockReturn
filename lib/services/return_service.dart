import '../core/database/database_helper.dart';
import '../core/utils/app_exceptions.dart';
import '../models/claim.dart';
import '../models/return_model.dart';
import 'code_generator.dart';
import 'inventory_service.dart';

class ReturnService {
  ReturnService({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  Future<List<ReturnOrder>> getReturns({
    String? query,
    int? supplierId,
    String? reason,
    String? claimType,
    String? startDate,
    String? endDate,
  }) async {
    final db = await _dbHelper.database;
    final conditions = <String>[];
    final args = <Object?>[];

    final trimmed = (query ?? '').trim();
    if (trimmed.isNotEmpty) {
      final like = '%$trimmed%';
      conditions.add('''
        (r.return_code LIKE ? OR r.invoice_reference LIKE ?
         OR pu.purchase_code LIKE ? OR s.name LIKE ? OR s.company_name LIKE ?)
      ''');
      args.addAll(List.filled(5, like));
    }
    if (supplierId != null) {
      conditions.add('r.supplier_id = ?');
      args.add(supplierId);
    }
    if (reason != null && reason.isNotEmpty) {
      conditions.add('r.return_reason = ?');
      args.add(reason);
    }
    if (claimType != null && claimType.isNotEmpty) {
      conditions.add('r.claim_type = ?');
      args.add(claimType);
    }
    if (startDate != null && startDate.isNotEmpty) {
      conditions.add('r.return_date >= ?');
      args.add(startDate);
    }
    if (endDate != null && endDate.isNotEmpty) {
      conditions.add('r.return_date <= ?');
      args.add(endDate);
    }

    final whereClause = conditions.isEmpty
        ? ''
        : 'WHERE ${conditions.join(' AND ')}';

    final rows = await db.rawQuery('''
      SELECT r.*,
        s.name AS supplier_name,
        pu.purchase_code,
        c.id AS claim_id,
        c.status AS claim_status
      FROM returns r
      INNER JOIN suppliers s ON s.id = r.supplier_id
      INNER JOIN purchases pu ON pu.id = r.purchase_id
      LEFT JOIN claims c ON c.return_id = r.id
      $whereClause
      ORDER BY r.return_date DESC, r.id DESC
    ''', args);

    return rows.map((r) => ReturnOrder.fromMap(r)).toList();
  }

  Future<({ReturnOrder order, Claim? claim})?> getReturnDetail(int id) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      '''
      SELECT r.*,
        s.name AS supplier_name,
        pu.purchase_code,
        c.id AS claim_id,
        c.status AS claim_status
      FROM returns r
      INNER JOIN suppliers s ON s.id = r.supplier_id
      INNER JOIN purchases pu ON pu.id = r.purchase_id
      LEFT JOIN claims c ON c.return_id = r.id
      WHERE r.id = ?
    ''',
      [id],
    );
    if (rows.isEmpty) return null;

    final itemRows = await db.rawQuery(
      '''
      SELECT ri.*, pr.name_en AS product_name_en, pr.name_bn AS product_name_bn, pr.unit
      FROM return_items ri
      INNER JOIN products pr ON pr.id = ri.product_id
      WHERE ri.return_id = ?
      ORDER BY ri.id ASC
    ''',
      [id],
    );

    final order = ReturnOrder.fromMap(
      rows.first,
      items: itemRows.map(ReturnItem.fromMap).toList(),
    );

    Claim? claim;
    final claimRows = await db.rawQuery(
      '''
      SELECT c.*, s.name AS supplier_name, r.return_code, r.return_date, r.return_reason
      FROM claims c
      INNER JOIN suppliers s ON s.id = c.supplier_id
      INNER JOIN returns r ON r.id = c.return_id
      WHERE c.return_id = ?
      LIMIT 1
    ''',
      [id],
    );
    if (claimRows.isNotEmpty) {
      final claimId = claimRows.first['id'] as int;
      final resRows = await db.query(
        'claim_resolutions',
        where: 'claim_id = ?',
        whereArgs: [claimId],
        orderBy: 'resolution_date DESC, id DESC',
      );
      claim = Claim.fromMap(
        claimRows.first,
        resolutions: resRows.map(ClaimResolution.fromMap).toList(),
      );
    }

    return (order: order, claim: claim);
  }

  Future<List<Map<String, dynamic>>> getProductReturnHistory(
    int productId,
  ) async {
    final db = await _dbHelper.database;
    return db.rawQuery(
      '''
      SELECT ri.*, r.return_code, r.return_date, r.return_reason, r.claim_type,
        s.name AS supplier_name, pr.unit
      FROM return_items ri
      INNER JOIN returns r ON r.id = ri.return_id
      INNER JOIN suppliers s ON s.id = r.supplier_id
      INNER JOIN products pr ON pr.id = ri.product_id
      WHERE ri.product_id = ?
      ORDER BY r.return_date DESC, r.id DESC
    ''',
      [productId],
    );
  }

  /// Creates a return order, deducts physical stock, and opens the corresponding claim
  /// atomically inside a single SQLite transaction.
  Future<({int returnId, int claimId})> createReturn({
    required int supplierId,
    required int purchaseId,
    String? invoiceReference,
    required String returnDate,
    required String returnReason,
    required String claimType,
    String? notes,
    required List<ReturnItem> items,
  }) async {
    if (items.isEmpty) {
      throw const BusinessRuleException('err_select_items');
    }

    final db = await _dbHelper.database;
    return db.transaction((txn) async {
      // Verify purchase exists and belongs to selected supplier
      final purchaseRows = await txn.query(
        'purchases',
        where: 'id = ?',
        whereArgs: [purchaseId],
        limit: 1,
      );
      if (purchaseRows.isEmpty) {
        throw const BusinessRuleException('err_required', 'Purchase not found');
      }
      if ((purchaseRows.first['supplier_id'] as int) != supplierId) {
        throw const BusinessRuleException(
          'err_delete_linked',
          'Supplier does not match the selected purchase',
        );
      }

      final now = DateTime.now().toIso8601String();
      final returnCode = await CodeGenerator.nextCode(
        txn,
        table: 'returns',
        column: 'return_code',
        prefix: 'RET',
      );

      final verifiedItems = <ReturnItem>[];
      int totalValuePoisha = 0;
      double totalQty = 0;

      for (final reqItem in items) {
        if (reqItem.returnQty <= 0) {
          throw const BusinessRuleException('err_positive_num');
        }

        // Load original purchase_item + already returned qty
        final piRows = await txn.rawQuery(
          '''
          SELECT pi.*,
            COALESCE((SELECT SUM(ri.return_qty) FROM return_items ri WHERE ri.purchase_item_id = pi.id), 0) AS prev_returned
          FROM purchase_items pi
          WHERE pi.id = ? AND pi.purchase_id = ?
          LIMIT 1
        ''',
          [reqItem.purchaseItemId, purchaseId],
        );

        if (piRows.isEmpty) {
          throw const BusinessRuleException(
            'err_required',
            'Purchase item not found in selected purchase',
          );
        }

        final pi = piRows.first;
        final purchasedQty = (pi['quantity'] as num).toDouble();
        final prevReturned = (pi['prev_returned'] as num).toDouble();
        final eligible = purchasedQty - prevReturned;
        final lineTotalPoisha = pi['line_total_poisha'] as int;
        final productId = pi['product_id'] as int;

        if (reqItem.returnQty > eligible + 0.0001) {
          throw const BusinessRuleException('err_return_exceeds_eligible');
        }

        final computedValue =
            (lineTotalPoisha * reqItem.returnQty / purchasedQty).round();
        final effectiveUnitPoisha = (lineTotalPoisha / purchasedQty).round();

        totalValuePoisha += computedValue;
        totalQty += reqItem.returnQty;

        verifiedItems.add(
          ReturnItem(
            purchaseItemId: reqItem.purchaseItemId,
            productId: productId,
            purchasedQty: purchasedQty,
            previouslyReturnedQty: prevReturned,
            returnQty: reqItem.returnQty,
            unitPricePoisha: effectiveUnitPoisha,
            returnValuePoisha: computedValue,
            conditionNote: reqItem.conditionNote,
            notes: reqItem.notes,
          ),
        );
      }

      final returnId = await txn.insert('returns', {
        'return_code': returnCode,
        'supplier_id': supplierId,
        'purchase_id': purchaseId,
        'invoice_reference':
            invoiceReference ?? purchaseRows.first['invoice_number'],
        'return_date': returnDate,
        'return_reason': returnReason,
        'claim_type': claimType,
        'total_return_value_poisha': totalValuePoisha,
        'total_return_qty': totalQty,
        'notes': notes,
        'created_at': now,
        'updated_at': now,
      });

      for (final item in verifiedItems) {
        await txn.insert('return_items', {
          'return_id': returnId,
          'purchase_item_id': item.purchaseItemId,
          'product_id': item.productId,
          'purchased_qty': item.purchasedQty,
          'previously_returned_qty': item.previouslyReturnedQty,
          'return_qty': item.returnQty,
          'unit_price_poisha': item.unitPricePoisha,
          'return_value_poisha': item.returnValuePoisha,
          'condition_note': item.conditionNote,
          'notes': item.notes,
        });

        await InventoryService.applyStockDelta(
          txn,
          productId: item.productId,
          delta: -item.returnQty,
          movementType: 'return_out',
          referenceType: 'return',
          referenceId: returnId,
          reason: 'Return $returnCode ($returnReason)',
          movementDate: returnDate,
        );
      }

      final claimCode = await CodeGenerator.nextCode(
        txn,
        table: 'claims',
        column: 'claim_code',
        prefix: 'CLM',
      );
      final initialStatus = claimType == 'pending_decision'
          ? 'waiting_supplier'
          : 'submitted';

      final claimId = await txn.insert('claims', {
        'claim_code': claimCode,
        'return_id': returnId,
        'supplier_id': supplierId,
        'claim_type': claimType,
        'status': initialStatus,
        'expected_amount_poisha': totalValuePoisha,
        'resolved_amount_poisha': 0,
        'expected_qty': totalQty,
        'resolved_qty': 0,
        'notes': notes,
        'created_at': now,
        'updated_at': now,
      });

      return (returnId: returnId, claimId: claimId);
    });
  }
}
