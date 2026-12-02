import '../core/database/database_helper.dart';
import '../models/ledger_and_dashboard.dart';

class LedgerService {
  LedgerService({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  Future<SupplierLedgerSummary> getSupplierSummary(int supplierId) async {
    final db = await _dbHelper.database;

    final purRes = await db.rawQuery(
      'SELECT COALESCE(SUM(total_amount_poisha), 0) AS total FROM purchases WHERE supplier_id = ?',
      [supplierId],
    );
    final payRes = await db.rawQuery(
      'SELECT COALESCE(SUM(amount_poisha), 0) AS total FROM purchase_payments WHERE supplier_id = ?',
      [supplierId],
    );
    final credRes = await db.rawQuery(
      'SELECT COALESCE(SUM(amount_poisha), 0) AS total FROM supplier_credit_adjustments WHERE supplier_id = ?',
      [supplierId],
    );
    final retRes = await db.rawQuery(
      'SELECT COALESCE(SUM(total_return_value_poisha), 0) AS total FROM returns WHERE supplier_id = ?',
      [supplierId],
    );
    final refRes = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(cr.amount_poisha), 0) AS total
      FROM claim_resolutions cr
      INNER JOIN claims c ON c.id = cr.claim_id
      WHERE c.supplier_id = ? AND cr.resolution_type = 'refund'
    ''',
      [supplierId],
    );

    final outRefRes = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(expected_amount_poisha - resolved_amount_poisha), 0) AS total
      FROM claims
      WHERE supplier_id = ?
        AND claim_type = 'cash_refund'
        AND status NOT IN ('fully_resolved', 'rejected', 'cancelled')
    ''',
      [supplierId],
    );

    final outRepRes = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(expected_qty - resolved_qty), 0) AS total
      FROM claims
      WHERE supplier_id = ?
        AND claim_type = 'product_replacement'
        AND status NOT IN ('fully_resolved', 'rejected', 'cancelled')
    ''',
      [supplierId],
    );

    return SupplierLedgerSummary(
      supplierId: supplierId,
      totalPurchasesPoisha: (purRes.first['total'] as int?) ?? 0,
      totalPaymentsPoisha: (payRes.first['total'] as int?) ?? 0,
      totalCreditAdjustmentsPoisha: (credRes.first['total'] as int?) ?? 0,
      totalReturnedValuePoisha: (retRes.first['total'] as int?) ?? 0,
      totalRefundReceivedPoisha: (refRes.first['total'] as int?) ?? 0,
      outstandingRefundPoisha: (outRefRes.first['total'] as int?) ?? 0,
      outstandingReplacementQty:
          (outRepRes.first['total'] as num?)?.toDouble() ?? 0,
    );
  }

  Future<List<LedgerEntry>> getSupplierLedgerEntries(int supplierId) async {
    final db = await _dbHelper.database;
    final entries = <LedgerEntry>[];

    final purchases = await db.query(
      'purchases',
      where: 'supplier_id = ?',
      whereArgs: [supplierId],
    );
    for (final p in purchases) {
      entries.add(
        LedgerEntry(
          date: p['purchase_date'] as String,
          type: 'purchase',
          title: 'Purchase ${p['purchase_code']}',
          subtitle: p['invoice_number'] as String?,
          creditPoisha: p['total_amount_poisha'] as int,
          paymentMethod: p['payment_method'] as String?,
          reference: p['invoice_number'] as String?,
        ),
      );
    }

    final payments = await db.query(
      'purchase_payments',
      where: 'supplier_id = ?',
      whereArgs: [supplierId],
    );
    for (final pay in payments) {
      entries.add(
        LedgerEntry(
          date: pay['payment_date'] as String,
          type: 'payment',
          title: 'Purchase Payment',
          subtitle: pay['notes'] as String?,
          debitPoisha: pay['amount_poisha'] as int,
          paymentMethod: pay['payment_method'] as String?,
          reference: pay['reference_number'] as String?,
        ),
      );
    }

    final returns = await db.query(
      'returns',
      where: 'supplier_id = ?',
      whereArgs: [supplierId],
    );
    for (final r in returns) {
      entries.add(
        LedgerEntry(
          date: r['return_date'] as String,
          type: 'return',
          title: 'Return ${r['return_code']}',
          subtitle: r['return_reason'] as String?,
          debitPoisha: r['total_return_value_poisha'] as int,
          quantity: (r['total_return_qty'] as num).toDouble(),
          reference: r['invoice_reference'] as String?,
        ),
      );
    }

    final resolutions = await db.rawQuery(
      '''
      SELECT cr.*, c.claim_code
      FROM claim_resolutions cr
      INNER JOIN claims c ON c.id = cr.claim_id
      WHERE c.supplier_id = ?
    ''',
      [supplierId],
    );
    for (final res in resolutions) {
      final resType = res['resolution_type'] as String;
      if (resType == 'refund') {
        entries.add(
          LedgerEntry(
            date: res['resolution_date'] as String,
            type: 'refund',
            title: 'Refund Received (${res['claim_code']})',
            subtitle: res['notes'] as String?,
            creditPoisha: res['amount_poisha'] as int,
            paymentMethod: res['payment_method'] as String?,
            reference: res['reference_number'] as String?,
          ),
        );
      } else if (resType == 'replacement') {
        entries.add(
          LedgerEntry(
            date: res['resolution_date'] as String,
            type: 'replacement',
            title: 'Replacement Received (${res['claim_code']})',
            subtitle: res['notes'] as String?,
            quantity: (res['quantity'] as num).toDouble(),
            reference: res['claim_code'] as String?,
          ),
        );
      } else if (resType == 'credit_adjustment') {
        entries.add(
          LedgerEntry(
            date: res['resolution_date'] as String,
            type: 'credit_adjustment',
            title: 'Supplier Credit Adjustment (${res['claim_code']})',
            subtitle: res['notes'] as String?,
            debitPoisha: res['amount_poisha'] as int,
            reference: res['reference_number'] as String?,
          ),
        );
      }
    }

    entries.sort((a, b) => b.date.compareTo(a.date));
    return entries;
  }
}
