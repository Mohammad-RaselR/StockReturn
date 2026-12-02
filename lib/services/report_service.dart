import '../core/database/database_helper.dart';

enum ReportType {
  purchaseSummary,
  supplierPurchase,
  productPurchase,
  returnSummary,
  supplierReturn,
  productReturn,
  damagedProducts,
  expiredProducts,
  pendingRefunds,
  receivedRefunds,
  pendingReplacements,
  supplierPayables,
  lowStock,
}

class ReportData {
  final ReportType type;
  final List<String> headers;
  final List<List<String>> rows;
  final int? totalAmountPoisha;
  final double? totalQty;

  const ReportData({
    required this.type,
    required this.headers,
    required this.rows,
    this.totalAmountPoisha,
    this.totalQty,
  });
}

class ReportService {
  ReportService({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  Future<List<Map<String, dynamic>>> fetchReportRaw(
    ReportType type, {
    required String startDate,
    required String endDate,
  }) async {
    final db = await _dbHelper.database;
    switch (type) {
      case ReportType.purchaseSummary:
        return db.rawQuery(
          '''
          SELECT pu.purchase_code, pu.purchase_date, pu.invoice_number, pu.purchase_type,
            pu.total_amount_poisha, s.name AS supplier_name
          FROM purchases pu
          INNER JOIN suppliers s ON s.id = pu.supplier_id
          WHERE pu.purchase_date BETWEEN ? AND ?
          ORDER BY pu.purchase_date DESC, pu.id DESC
        ''',
          [startDate, endDate],
        );

      case ReportType.supplierPurchase:
        return db.rawQuery(
          '''
          SELECT s.name AS supplier_name, s.company_name,
            COUNT(pu.id) AS purchase_count,
            COALESCE(SUM(pu.total_amount_poisha), 0) AS total_amount_poisha
          FROM purchases pu
          INNER JOIN suppliers s ON s.id = pu.supplier_id
          WHERE pu.purchase_date BETWEEN ? AND ?
          GROUP BY s.id
          ORDER BY total_amount_poisha DESC
        ''',
          [startDate, endDate],
        );

      case ReportType.productPurchase:
        return db.rawQuery(
          '''
          SELECT pr.name_en, pr.name_bn, pr.unit,
            COALESCE(SUM(pi.quantity), 0) AS total_qty,
            COALESCE(SUM(pi.line_total_poisha), 0) AS total_amount_poisha
          FROM purchase_items pi
          INNER JOIN purchases pu ON pu.id = pi.purchase_id
          INNER JOIN products pr ON pr.id = pi.product_id
          WHERE pu.purchase_date BETWEEN ? AND ?
          GROUP BY pr.id
          ORDER BY total_amount_poisha DESC
        ''',
          [startDate, endDate],
        );

      case ReportType.returnSummary:
        return db.rawQuery(
          '''
          SELECT r.return_code, r.return_date, r.return_reason, r.claim_type,
            r.total_return_qty, r.total_return_value_poisha, s.name AS supplier_name
          FROM returns r
          INNER JOIN suppliers s ON s.id = r.supplier_id
          WHERE r.return_date BETWEEN ? AND ?
          ORDER BY r.return_date DESC, r.id DESC
        ''',
          [startDate, endDate],
        );

      case ReportType.supplierReturn:
        return db.rawQuery(
          '''
          SELECT s.name AS supplier_name,
            COUNT(r.id) AS return_count,
            COALESCE(SUM(r.total_return_qty), 0) AS total_qty,
            COALESCE(SUM(r.total_return_value_poisha), 0) AS total_amount_poisha
          FROM returns r
          INNER JOIN suppliers s ON s.id = r.supplier_id
          WHERE r.return_date BETWEEN ? AND ?
          GROUP BY s.id
          ORDER BY total_amount_poisha DESC
        ''',
          [startDate, endDate],
        );

      case ReportType.productReturn:
        return db.rawQuery(
          '''
          SELECT pr.name_en, pr.name_bn, pr.unit,
            COALESCE(SUM(ri.return_qty), 0) AS total_qty,
            COALESCE(SUM(ri.return_value_poisha), 0) AS total_amount_poisha
          FROM return_items ri
          INNER JOIN returns r ON r.id = ri.return_id
          INNER JOIN products pr ON pr.id = ri.product_id
          WHERE r.return_date BETWEEN ? AND ?
          GROUP BY pr.id
          ORDER BY total_amount_poisha DESC
        ''',
          [startDate, endDate],
        );

      case ReportType.damagedProducts:
        return db.rawQuery(
          '''
          SELECT r.return_code, r.return_date, s.name AS supplier_name,
            pr.name_en, pr.name_bn, pr.unit, ri.return_qty, ri.return_value_poisha
          FROM return_items ri
          INNER JOIN returns r ON r.id = ri.return_id
          INNER JOIN suppliers s ON s.id = r.supplier_id
          INNER JOIN products pr ON pr.id = ri.product_id
          WHERE r.return_reason IN ('damaged', 'damaged_packaging', 'defective')
            AND r.return_date BETWEEN ? AND ?
          ORDER BY r.return_date DESC
        ''',
          [startDate, endDate],
        );

      case ReportType.expiredProducts:
        return db.rawQuery(
          '''
          SELECT r.return_code, r.return_date, s.name AS supplier_name,
            pr.name_en, pr.name_bn, pr.unit, ri.return_qty, ri.return_value_poisha
          FROM return_items ri
          INNER JOIN returns r ON r.id = ri.return_id
          INNER JOIN suppliers s ON s.id = r.supplier_id
          INNER JOIN products pr ON pr.id = ri.product_id
          WHERE r.return_reason = 'expired'
            AND r.return_date BETWEEN ? AND ?
          ORDER BY r.return_date DESC
        ''',
          [startDate, endDate],
        );

      case ReportType.pendingRefunds:
        return db.rawQuery(
          '''
          SELECT c.claim_code, r.return_date, s.name AS supplier_name,
            c.expected_amount_poisha, c.resolved_amount_poisha,
            (c.expected_amount_poisha - c.resolved_amount_poisha) AS outstanding_poisha,
            c.status
          FROM claims c
          INNER JOIN returns r ON r.id = c.return_id
          INNER JOIN suppliers s ON s.id = c.supplier_id
          WHERE c.claim_type IN ('cash_refund', 'credit_adjustment', 'pending_decision')
            AND c.status NOT IN ('fully_resolved', 'rejected', 'cancelled')
            AND (c.expected_amount_poisha - c.resolved_amount_poisha) > 0
            AND r.return_date BETWEEN ? AND ?
          ORDER BY r.return_date ASC
        ''',
          [startDate, endDate],
        );

      case ReportType.receivedRefunds:
        return db.rawQuery(
          '''
          SELECT c.claim_code, cr.resolution_date, s.name AS supplier_name,
            cr.payment_method, cr.reference_number, cr.amount_poisha
          FROM claim_resolutions cr
          INNER JOIN claims c ON c.id = cr.claim_id
          INNER JOIN suppliers s ON s.id = c.supplier_id
          WHERE cr.resolution_type = 'refund'
            AND cr.resolution_date BETWEEN ? AND ?
          ORDER BY cr.resolution_date DESC
        ''',
          [startDate, endDate],
        );

      case ReportType.pendingReplacements:
        return db.rawQuery(
          '''
          SELECT c.claim_code, r.return_date, s.name AS supplier_name,
            c.expected_qty, c.resolved_qty,
            (c.expected_qty - c.resolved_qty) AS outstanding_qty,
            c.status
          FROM claims c
          INNER JOIN returns r ON r.id = c.return_id
          INNER JOIN suppliers s ON s.id = c.supplier_id
          WHERE c.claim_type = 'product_replacement'
            AND c.status NOT IN ('fully_resolved', 'rejected', 'cancelled')
            AND (c.expected_qty - c.resolved_qty) > 0
            AND r.return_date BETWEEN ? AND ?
          ORDER BY r.return_date ASC
        ''',
          [startDate, endDate],
        );

      case ReportType.supplierPayables:
        return db.rawQuery('''
          SELECT s.id, s.name AS supplier_name, s.phone,
            COALESCE((SELECT SUM(total_amount_poisha) FROM purchases WHERE supplier_id = s.id), 0) AS total_purchases,
            COALESCE((SELECT SUM(amount_poisha) FROM purchase_payments WHERE supplier_id = s.id), 0) AS total_paid,
            COALESCE((SELECT SUM(amount_poisha) FROM supplier_credit_adjustments WHERE supplier_id = s.id), 0) AS total_credit_adj
          FROM suppliers s
          ORDER BY (total_purchases - total_paid - total_credit_adj) DESC
        ''');

      case ReportType.lowStock:
        return db.rawQuery('''
          SELECT p.product_code, p.name_en, p.name_bn, p.unit,
            p.current_stock, p.min_stock
          FROM products p
          WHERE p.current_stock <= p.min_stock
          ORDER BY (p.min_stock - p.current_stock) DESC, p.name_en ASC
        ''');
    }
  }
}
