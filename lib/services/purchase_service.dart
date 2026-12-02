import '../core/database/database_helper.dart';
import '../core/utils/app_exceptions.dart';
import '../models/purchase.dart';
import 'code_generator.dart';
import 'inventory_service.dart';

class PurchaseService {
  PurchaseService({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  Future<List<Purchase>> getPurchases({
    String? query,
    int? supplierId,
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
        (pu.purchase_code LIKE ? OR pu.invoice_number LIKE ?
         OR pu.mushak_reference LIKE ? OR s.name LIKE ? OR s.company_name LIKE ?)
      ''');
      args.addAll(List.filled(5, like));
    }
    if (supplierId != null) {
      conditions.add('pu.supplier_id = ?');
      args.add(supplierId);
    }
    if (startDate != null && startDate.isNotEmpty) {
      conditions.add('pu.purchase_date >= ?');
      args.add(startDate);
    }
    if (endDate != null && endDate.isNotEmpty) {
      conditions.add('pu.purchase_date <= ?');
      args.add(endDate);
    }

    final whereClause = conditions.isEmpty
        ? ''
        : 'WHERE ${conditions.join(' AND ')}';

    final rows = await db.rawQuery('''
      SELECT pu.*,
        s.name AS supplier_name,
        COALESCE((SELECT SUM(pp.amount_poisha) FROM purchase_payments pp WHERE pp.purchase_id = pu.id), 0) AS paid_amount_poisha,
        COALESCE((SELECT SUM(sca.amount_poisha) FROM supplier_credit_adjustments sca WHERE sca.related_purchase_id = pu.id), 0) AS credit_adjusted_poisha
      FROM purchases pu
      INNER JOIN suppliers s ON s.id = pu.supplier_id
      $whereClause
      ORDER BY pu.purchase_date DESC, pu.id DESC
    ''', args);

    return rows.map((r) => Purchase.fromMap(r)).toList();
  }

  Future<Purchase?> getPurchaseById(int id) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      '''
      SELECT pu.*,
        s.name AS supplier_name,
        COALESCE((SELECT SUM(pp.amount_poisha) FROM purchase_payments pp WHERE pp.purchase_id = pu.id), 0) AS paid_amount_poisha,
        COALESCE((SELECT SUM(sca.amount_poisha) FROM supplier_credit_adjustments sca WHERE sca.related_purchase_id = pu.id), 0) AS credit_adjusted_poisha
      FROM purchases pu
      INNER JOIN suppliers s ON s.id = pu.supplier_id
      WHERE pu.id = ?
    ''',
      [id],
    );
    if (rows.isEmpty) return null;

    final itemRows = await db.rawQuery(
      '''
      SELECT pi.*,
        pr.name_en AS product_name_en,
        pr.name_bn AS product_name_bn,
        COALESCE((SELECT SUM(ri.return_qty) FROM return_items ri WHERE ri.purchase_item_id = pi.id), 0) AS returned_qty
      FROM purchase_items pi
      INNER JOIN products pr ON pr.id = pi.product_id
      WHERE pi.purchase_id = ?
      ORDER BY pi.id ASC
    ''',
      [id],
    );

    final paymentRows = await db.query(
      'purchase_payments',
      where: 'purchase_id = ?',
      whereArgs: [id],
      orderBy: 'payment_date DESC, id DESC',
    );

    return Purchase.fromMap(
      rows.first,
      items: itemRows.map(PurchaseItem.fromMap).toList(),
      payments: paymentRows.map(PurchasePayment.fromMap).toList(),
    );
  }

  Future<List<Map<String, dynamic>>> getProductPurchaseHistory(
    int productId,
  ) async {
    final db = await _dbHelper.database;
    return db.rawQuery(
      '''
      SELECT pi.*, pu.purchase_code, pu.purchase_date, pu.invoice_number,
        s.name AS supplier_name
      FROM purchase_items pi
      INNER JOIN purchases pu ON pu.id = pi.purchase_id
      INNER JOIN suppliers s ON s.id = pu.supplier_id
      WHERE pi.product_id = ?
      ORDER BY pu.purchase_date DESC, pu.id DESC
    ''',
      [productId],
    );
  }

  Future<int> createPurchase({
    required Purchase purchase,
    required List<PurchaseItem> items,
    int initialPaidPoisha = 0,
    String? paymentReference,
  }) async {
    if (items.isEmpty) {
      throw const BusinessRuleException('err_select_items');
    }
    if (initialPaidPoisha < 0 ||
        initialPaidPoisha > purchase.totalAmountPoisha) {
      throw const BusinessRuleException('err_payment_exceeds');
    }

    final db = await _dbHelper.database;
    return db.transaction((txn) async {
      final now = DateTime.now().toIso8601String();
      final code = purchase.purchaseCode.isNotEmpty
          ? purchase.purchaseCode
          : await CodeGenerator.nextCode(
              txn,
              table: 'purchases',
              column: 'purchase_code',
              prefix: 'PUR',
            );

      final purchaseId = await txn.insert('purchases', {
        'purchase_code': code,
        'supplier_id': purchase.supplierId,
        'purchase_date': purchase.purchaseDate,
        'invoice_number': purchase.invoiceNumber,
        'mushak_reference': purchase.mushakReference,
        'purchase_type': purchase.purchaseType,
        'payment_method': purchase.paymentMethod,
        'subtotal_poisha': purchase.subtotalPoisha,
        'discount_poisha': purchase.discountPoisha,
        'vat_percent': purchase.vatPercent,
        'vat_amount_poisha': purchase.vatAmountPoisha,
        'total_amount_poisha': purchase.totalAmountPoisha,
        'notes': purchase.notes,
        'created_at': now,
        'updated_at': now,
      });

      for (final item in items) {
        if (item.quantity <= 0) {
          throw const BusinessRuleException('err_positive_num');
        }
        await txn.insert('purchase_items', {
          'purchase_id': purchaseId,
          'product_id': item.productId,
          'quantity': item.quantity,
          'unit': item.unit,
          'unit_price_poisha': item.unitPricePoisha,
          'discount_poisha': item.discountPoisha,
          'vat_percent': item.vatPercent,
          'vat_amount_poisha': item.vatAmountPoisha,
          'line_total_poisha': item.lineTotalPoisha,
        });

        await InventoryService.applyStockDelta(
          txn,
          productId: item.productId,
          delta: item.quantity,
          movementType: 'purchase_in',
          referenceType: 'purchase',
          referenceId: purchaseId,
          reason: 'Purchase $code',
          movementDate: purchase.purchaseDate,
        );
      }

      if (initialPaidPoisha > 0) {
        await txn.insert('purchase_payments', {
          'supplier_id': purchase.supplierId,
          'purchase_id': purchaseId,
          'payment_date': purchase.purchaseDate,
          'amount_poisha': initialPaidPoisha,
          'payment_method': purchase.paymentMethod,
          'reference_number': paymentReference,
          'notes': 'Initial payment on purchase $code',
          'created_at': now,
        });
      }

      return purchaseId;
    });
  }

  Future<void> updatePurchase({
    required Purchase purchase,
    required List<PurchaseItem> newItems,
  }) async {
    if (purchase.id == null) {
      throw const BusinessRuleException('err_required', 'Missing purchase ID');
    }
    if (newItems.isEmpty) {
      throw const BusinessRuleException('err_select_items');
    }

    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      final purchaseId = purchase.id!;
      final now = DateTime.now().toIso8601String();

      // Check already paid + credit adjusted against new total
      final paidRes = await txn.rawQuery(
        '''
        SELECT
          COALESCE((SELECT SUM(amount_poisha) FROM purchase_payments WHERE purchase_id = ?), 0) AS paid,
          COALESCE((SELECT SUM(amount_poisha) FROM supplier_credit_adjustments WHERE related_purchase_id = ?), 0) AS credit_adj
      ''',
        [purchaseId, purchaseId],
      );
      final existingPaid = (paidRes.first['paid'] as int?) ?? 0;
      final existingCredit = (paidRes.first['credit_adj'] as int?) ?? 0;
      if (purchase.totalAmountPoisha < existingPaid + existingCredit) {
        throw const BusinessRuleException(
          'err_payment_exceeds',
          'New total is less than existing payments/credits',
        );
      }

      // Check existing items & returned quantities
      final oldItemRows = await txn.rawQuery(
        '''
        SELECT pi.*,
          COALESCE((SELECT SUM(ri.return_qty) FROM return_items ri WHERE ri.purchase_item_id = pi.id), 0) AS returned_qty
        FROM purchase_items pi
        WHERE pi.purchase_id = ?
      ''',
        [purchaseId],
      );

      final hasAnyReturn = oldItemRows.any(
        (r) => ((r['returned_qty'] as num?)?.toDouble() ?? 0) > 0,
      );
      final oldPurchaseRows = await txn.query(
        'purchases',
        where: 'id = ?',
        whereArgs: [purchaseId],
        limit: 1,
      );
      if (oldPurchaseRows.isEmpty) {
        throw const BusinessRuleException('err_required', 'Purchase not found');
      }
      final oldSupplierId = oldPurchaseRows.first['supplier_id'] as int;
      if (hasAnyReturn && oldSupplierId != purchase.supplierId) {
        throw const BusinessRuleException(
          'err_delete_linked',
          'Cannot change supplier when returns exist',
        );
      }

      final oldById = <int, Map<String, dynamic>>{
        for (final r in oldItemRows) r['id'] as int: r,
      };
      final newIds = newItems
          .where((i) => i.id != null)
          .map((i) => i.id!)
          .toSet();

      // Validate deletions & quantity reductions against returned_qty
      for (final entry in oldById.entries) {
        final returnedQty =
            (entry.value['returned_qty'] as num?)?.toDouble() ?? 0;
        if (!newIds.contains(entry.key) && returnedQty > 0) {
          throw const BusinessRuleException(
            'err_delete_linked',
            'Cannot remove item with existing returns',
          );
        }
      }

      for (final item in newItems) {
        if (item.quantity <= 0) {
          throw const BusinessRuleException('err_positive_num');
        }
        if (item.id != null && oldById.containsKey(item.id)) {
          final old = oldById[item.id]!;
          final returnedQty = (old['returned_qty'] as num?)?.toDouble() ?? 0;
          if (returnedQty > 0 && item.productId != (old['product_id'] as int)) {
            throw const BusinessRuleException(
              'err_delete_linked',
              'Cannot change product of item with existing returns',
            );
          }
          if (item.quantity + 0.0001 < returnedQty) {
            throw const BusinessRuleException(
              'err_return_exceeds_eligible',
              'Quantity cannot be less than returned quantity',
            );
          }
        }
      }

      // Compute net stock deltas by productId
      final stockDeltas = <int, double>{};
      for (final old in oldItemRows) {
        final pid = old['product_id'] as int;
        final qty = (old['quantity'] as num).toDouble();
        stockDeltas[pid] = (stockDeltas[pid] ?? 0) - qty;
      }
      for (final item in newItems) {
        stockDeltas[item.productId] =
            (stockDeltas[item.productId] ?? 0) + item.quantity;
      }

      // Apply net stock deltas safely
      for (final entry in stockDeltas.entries) {
        if (entry.value.abs() > 0.0001) {
          await InventoryService.applyStockDelta(
            txn,
            productId: entry.key,
            delta: entry.value,
            movementType: entry.value > 0 ? 'purchase_in' : 'purchase_reversal',
            referenceType: 'purchase_edit',
            referenceId: purchaseId,
            reason: 'Purchase ${purchase.purchaseCode} updated',
            movementDate: purchase.purchaseDate,
          );
        }
      }

      // Delete removed purchase items
      for (final oldId in oldById.keys) {
        if (!newIds.contains(oldId)) {
          await txn.delete(
            'purchase_items',
            where: 'id = ?',
            whereArgs: [oldId],
          );
        }
      }

      // Update existing or insert new items
      for (final item in newItems) {
        final data = {
          'purchase_id': purchaseId,
          'product_id': item.productId,
          'quantity': item.quantity,
          'unit': item.unit,
          'unit_price_poisha': item.unitPricePoisha,
          'discount_poisha': item.discountPoisha,
          'vat_percent': item.vatPercent,
          'vat_amount_poisha': item.vatAmountPoisha,
          'line_total_poisha': item.lineTotalPoisha,
        };
        if (item.id != null && oldById.containsKey(item.id)) {
          await txn.update(
            'purchase_items',
            data,
            where: 'id = ?',
            whereArgs: [item.id],
          );
        } else {
          await txn.insert('purchase_items', data);
        }
      }

      // Update purchase header
      await txn.update(
        'purchases',
        {
          'supplier_id': purchase.supplierId,
          'purchase_date': purchase.purchaseDate,
          'invoice_number': purchase.invoiceNumber,
          'mushak_reference': purchase.mushakReference,
          'purchase_type': purchase.purchaseType,
          'payment_method': purchase.paymentMethod,
          'subtotal_poisha': purchase.subtotalPoisha,
          'discount_poisha': purchase.discountPoisha,
          'vat_percent': purchase.vatPercent,
          'vat_amount_poisha': purchase.vatAmountPoisha,
          'total_amount_poisha': purchase.totalAmountPoisha,
          'notes': purchase.notes,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [purchaseId],
      );
    });
  }

  Future<void> deletePurchase(int purchaseId) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      final linkedReturns = await txn.rawQuery(
        'SELECT COUNT(*) AS cnt FROM returns WHERE purchase_id = ?',
        [purchaseId],
      );
      final linkedCredits = await txn.rawQuery(
        'SELECT COUNT(*) AS cnt FROM supplier_credit_adjustments WHERE related_purchase_id = ?',
        [purchaseId],
      );
      if (((linkedReturns.first['cnt'] as int?) ?? 0) > 0 ||
          ((linkedCredits.first['cnt'] as int?) ?? 0) > 0) {
        throw const BusinessRuleException('err_delete_linked');
      }

      final purchaseRows = await txn.query(
        'purchases',
        where: 'id = ?',
        whereArgs: [purchaseId],
        limit: 1,
      );
      if (purchaseRows.isEmpty) return;
      final code = purchaseRows.first['purchase_code'] as String;
      final date = purchaseRows.first['purchase_date'] as String;

      final items = await txn.query(
        'purchase_items',
        where: 'purchase_id = ?',
        whereArgs: [purchaseId],
      );
      for (final item in items) {
        final pid = item['product_id'] as int;
        final qty = (item['quantity'] as num).toDouble();
        await InventoryService.applyStockDelta(
          txn,
          productId: pid,
          delta: -qty,
          movementType: 'purchase_reversal',
          referenceType: 'purchase_delete',
          referenceId: purchaseId,
          reason: 'Purchase $code deleted',
          movementDate: date,
        );
      }

      await txn.delete('purchases', where: 'id = ?', whereArgs: [purchaseId]);
    });
  }

  Future<int> recordPayment(PurchasePayment payment) async {
    if (payment.amountPoisha <= 0) {
      throw const BusinessRuleException('err_positive_num');
    }
    final db = await _dbHelper.database;
    return db.transaction((txn) async {
      if (payment.purchaseId != null) {
        final rows = await txn.rawQuery(
          '''
          SELECT pu.total_amount_poisha,
            COALESCE((SELECT SUM(pp.amount_poisha) FROM purchase_payments pp WHERE pp.purchase_id = pu.id), 0) AS paid,
            COALESCE((SELECT SUM(sca.amount_poisha) FROM supplier_credit_adjustments sca WHERE sca.related_purchase_id = pu.id), 0) AS credit_adj
          FROM purchases pu
          WHERE pu.id = ?
        ''',
          [payment.purchaseId],
        );
        if (rows.isEmpty) {
          throw const BusinessRuleException(
            'err_required',
            'Purchase not found',
          );
        }
        final total = rows.first['total_amount_poisha'] as int;
        final paid = rows.first['paid'] as int;
        final creditAdj = rows.first['credit_adj'] as int;
        final outstanding = total - paid - creditAdj;
        if (payment.amountPoisha > outstanding) {
          throw const BusinessRuleException('err_payment_exceeds');
        }
      }
      return txn.insert('purchase_payments', payment.toMap());
    });
  }
}
