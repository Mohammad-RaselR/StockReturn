import '../core/database/database_helper.dart';
import '../models/claim.dart';
import '../models/ledger_and_dashboard.dart';
import 'claim_service.dart';

class DashboardService {
  DashboardService({DatabaseHelper? dbHelper, ClaimService? claimService})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance,
      _claimService = claimService ?? ClaimService(dbHelper: dbHelper);

  final DatabaseHelper _dbHelper;
  final ClaimService _claimService;

  Future<DashboardSummary> getSummary() async {
    final db = await _dbHelper.database;

    final supCnt =
        ((await db.rawQuery('SELECT COUNT(*) AS c FROM suppliers')).first['c']
            as int?) ??
        0;
    final prdCnt =
        ((await db.rawQuery('SELECT COUNT(*) AS c FROM products')).first['c']
            as int?) ??
        0;

    final purAgg = (await db.rawQuery(
      'SELECT COUNT(*) AS cnt, COALESCE(SUM(total_amount_poisha), 0) AS total FROM purchases',
    )).first;
    final retAgg = (await db.rawQuery(
      'SELECT COUNT(*) AS cnt, COALESCE(SUM(total_return_value_poisha), 0) AS total FROM returns',
    )).first;

    final pendingClaimsCnt =
        ((await db.rawQuery(
              "SELECT COUNT(*) AS c FROM claims WHERE status NOT IN ('fully_resolved', 'rejected', 'cancelled')",
            )).first['c']
            as int?) ??
        0;

    final pendingRefundPoisha =
        ((await db.rawQuery('''
      SELECT COALESCE(SUM(expected_amount_poisha - resolved_amount_poisha), 0) AS total
      FROM claims
      WHERE claim_type IN ('cash_refund', 'credit_adjustment', 'pending_decision')
        AND status NOT IN ('fully_resolved', 'rejected', 'cancelled')
    ''')).first['total']
            as int?) ??
        0;

    final pendingReplacementQty =
        ((await db.rawQuery('''
      SELECT COALESCE(SUM(expected_qty - resolved_qty), 0) AS total
      FROM claims
      WHERE claim_type = 'product_replacement'
        AND status NOT IN ('fully_resolved', 'rejected', 'cancelled')
    ''')).first['total']
                as num?)
            ?.toDouble() ??
        0;

    return DashboardSummary(
      totalSuppliers: supCnt,
      totalProducts: prdCnt,
      totalPurchasesCount: (purAgg['cnt'] as int?) ?? 0,
      totalPurchasesPoisha: (purAgg['total'] as int?) ?? 0,
      totalReturnsCount: (retAgg['cnt'] as int?) ?? 0,
      totalReturnsPoisha: (retAgg['total'] as int?) ?? 0,
      pendingClaimsCount: pendingClaimsCnt,
      pendingRefundPoisha: pendingRefundPoisha,
      pendingReplacementQty: pendingReplacementQty,
    );
  }

  Future<List<Claim>> getPendingClaims({int limit = 10}) async {
    final claims = await _claimService.getClaims(pendingOnly: true);
    return claims.take(limit).toList();
  }

  Future<List<RecentActivityItem>> getRecentActivity({int limit = 12}) async {
    final db = await _dbHelper.database;
    final activities = <RecentActivityItem>[];

    final purchases = await db.rawQuery('''
      SELECT pu.id, pu.purchase_code, pu.purchase_date, pu.total_amount_poisha, s.name AS supplier_name
      FROM purchases pu
      INNER JOIN suppliers s ON s.id = pu.supplier_id
      ORDER BY pu.purchase_date DESC, pu.id DESC
      LIMIT 6
    ''');
    for (final p in purchases) {
      activities.add(
        RecentActivityItem(
          type: 'purchase',
          date: p['purchase_date'] as String,
          title: '${p['purchase_code']} • ${p['supplier_name']}',
          subtitle: 'purchase',
          amountPoisha: p['total_amount_poisha'] as int,
          referenceId: p['id'] as int,
        ),
      );
    }

    final returns = await db.rawQuery('''
      SELECT r.id, r.return_code, r.return_date, r.total_return_value_poisha, r.total_return_qty, s.name AS supplier_name
      FROM returns r
      INNER JOIN suppliers s ON s.id = r.supplier_id
      ORDER BY r.return_date DESC, r.id DESC
      LIMIT 6
    ''');
    for (final r in returns) {
      activities.add(
        RecentActivityItem(
          type: 'return',
          date: r['return_date'] as String,
          title: '${r['return_code']} • ${r['supplier_name']}',
          subtitle: 'return',
          amountPoisha: r['total_return_value_poisha'] as int,
          quantity: (r['total_return_qty'] as num).toDouble(),
          referenceId: r['id'] as int,
        ),
      );
    }

    final resolutions = await db.rawQuery('''
      SELECT cr.id, cr.claim_id, cr.resolution_type, cr.resolution_date, cr.amount_poisha, cr.quantity,
        c.claim_code, s.name AS supplier_name
      FROM claim_resolutions cr
      INNER JOIN claims c ON c.id = cr.claim_id
      INNER JOIN suppliers s ON s.id = c.supplier_id
      WHERE cr.resolution_type IN ('refund', 'replacement')
      ORDER BY cr.resolution_date DESC, cr.id DESC
      LIMIT 6
    ''');
    for (final res in resolutions) {
      final type = res['resolution_type'] as String;
      activities.add(
        RecentActivityItem(
          type: type,
          date: res['resolution_date'] as String,
          title: '${res['claim_code']} • ${res['supplier_name']}',
          subtitle: type,
          amountPoisha: type == 'refund' ? res['amount_poisha'] as int : null,
          quantity: type == 'replacement'
              ? (res['quantity'] as num).toDouble()
              : null,
          referenceId: res['claim_id'] as int,
        ),
      );
    }

    activities.sort((a, b) => b.date.compareTo(a.date));
    return activities.take(limit).toList();
  }
}
