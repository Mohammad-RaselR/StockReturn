import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_exceptions.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/claim.dart';
import '../../models/ledger_and_dashboard.dart';
import '../../models/purchase.dart';
import '../../models/return_model.dart';
import '../../models/supplier.dart';
import '../../providers/app_provider.dart';
import '../claims/claim_detail_screen.dart';
import '../ledger/supplier_ledger_screen.dart';
import '../purchases/purchase_detail_screen.dart';
import '../returns/return_detail_screen.dart';
import 'supplier_form_screen.dart';

class SupplierDetailScreen extends StatefulWidget {
  const SupplierDetailScreen({super.key, required this.supplierId});

  final int supplierId;

  @override
  State<SupplierDetailScreen> createState() => _SupplierDetailScreenState();
}

class _SupplierDetailScreenState extends State<SupplierDetailScreen> {
  Supplier? _supplier;
  SupplierLedgerSummary? _summary;
  List<Purchase> _purchases = [];
  List<ReturnOrder> _returns = [];
  List<Claim> _claims = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final provider = context.read<AppProvider>();
    final s = await provider.supplierService.getSupplierById(widget.supplierId);
    if (s == null) {
      if (mounted) Navigator.pop(context);
      return;
    }
    final summary = await provider.ledgerService.getSupplierSummary(
      widget.supplierId,
    );
    final purchases = await provider.purchaseService.getPurchases(
      supplierId: widget.supplierId,
    );
    final returns = await provider.returnService.getReturns(
      supplierId: widget.supplierId,
    );
    final claims = await provider.claimService.getClaims(
      supplierId: widget.supplierId,
    );

    if (mounted) {
      setState(() {
        _supplier = s;
        _summary = summary;
        _purchases = purchases;
        _returns = returns;
        _claims = claims;
        _loading = false;
      });
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.tr('confirm_delete_title'),
      message: l10n.tr('confirm_delete_msg'),
    );
    if (!ok || !mounted) return;

    final provider = context.read<AppProvider>();
    try {
      await provider.supplierService.deleteSupplier(widget.supplierId);
      provider.notifyDataChanged();
      if (mounted) Navigator.pop(context);
    } on BusinessRuleException catch (e) {
      if (mounted) {
        showAppSnackBar(context, l10n.tr(e.messageKey), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isBn = l10n.isBangla;
    final datePattern = context.select<AppProvider, String>(
      (p) => p.settings.dateFormat,
    );

    if (_loading || _supplier == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tr('supplier_details'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final s = _supplier!;
    final sum = _summary!;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SupplierFormScreen(existing: s),
                ),
              );
              _load();
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _delete,
          ),
        ],
      ),
      body: DefaultTabController(
        length: 4,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              s.displayTitle,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            s.supplierCode,
                            style: const TextStyle(
                              color: AppTheme.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      if (s.phone != null && s.phone!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text('${l10n.tr('mobile_number')}: ${s.phone}'),
                      ],
                      if (s.locationSummary.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          s.locationSummary,
                          style: const TextStyle(color: AppTheme.textMuted),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _MiniMetric(
                              label: l10n.tr('outstanding_payable'),
                              value: CurrencyFormatter.formatPoisha(
                                sum.outstandingPayablePoisha,
                                isBangla: isBn,
                              ),
                              color: AppTheme.primaryNavy,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _MiniMetric(
                              label: l10n.tr('outstanding_refund'),
                              value: CurrencyFormatter.formatPoisha(
                                sum.outstandingRefundPoisha,
                                isBangla: isBn,
                              ),
                              color: AppTheme.statusDanger,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  SupplierLedgerScreen(initialSupplierId: s.id),
                            ),
                          ),
                          icon: const Icon(
                            Icons.account_balance_wallet_outlined,
                            size: 18,
                          ),
                          label: Text(l10n.tr('supplier_ledger')),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            TabBar(
              isScrollable: true,
              tabs: [
                Tab(text: l10n.tr('purchase_history')),
                Tab(text: l10n.tr('return_history')),
                Tab(text: l10n.tr('pending_claims')),
                Tab(text: l10n.tr('refunds_replacements')),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _purchases.isEmpty
                      ? EmptyStateView(
                          icon: Icons.shopping_cart_outlined,
                          message: l10n.tr('no_data'),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _purchases.length,
                          itemBuilder: (_, i) {
                            final p = _purchases[i];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                title: Text(p.purchaseCode),
                                subtitle: Text(
                                  DateFormatter.formatDisplay(
                                    p.purchaseDate,
                                    pattern: datePattern,
                                    isBangla: isBn,
                                  ),
                                ),
                                trailing: Text(
                                  CurrencyFormatter.formatPoisha(
                                    p.totalAmountPoisha,
                                    isBangla: isBn,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        PurchaseDetailScreen(purchaseId: p.id!),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                  _returns.isEmpty
                      ? EmptyStateView(
                          icon: Icons.assignment_return_outlined,
                          message: l10n.tr('no_data'),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _returns.length,
                          itemBuilder: (_, i) {
                            final r = _returns[i];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                title: Text(r.returnCode),
                                subtitle: Text(
                                  '${l10n.returnReasonLabel(r.returnReason)} • ${DateFormatter.formatDisplay(r.returnDate, pattern: datePattern, isBangla: isBn)}',
                                ),
                                trailing: Text(
                                  CurrencyFormatter.formatPoisha(
                                    r.totalReturnValuePoisha,
                                    isBangla: isBn,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ReturnDetailScreen(returnId: r.id!),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                  _claims.where((c) => !c.isClosed).isEmpty
                      ? EmptyStateView(
                          icon: Icons.pending_actions_outlined,
                          message: l10n.tr('no_data'),
                        )
                      : ListView(
                          padding: const EdgeInsets.all(12),
                          children: _claims
                              .where((c) => !c.isClosed)
                              .map(
                                (c) => Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    title: Text(c.claimCode),
                                    subtitle: Text(
                                      l10n.claimTypeLabel(c.claimType),
                                    ),
                                    trailing: StatusBadge.fromClaimStatus(
                                      context,
                                      c.status,
                                    ),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            ClaimDetailScreen(claimId: c.id!),
                                      ),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                  _claims.isEmpty
                      ? EmptyStateView(
                          icon: Icons.history,
                          message: l10n.tr('no_data'),
                        )
                      : ListView(
                          padding: const EdgeInsets.all(12),
                          children: _claims
                              .map(
                                (c) => Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    title: Text(
                                      '${c.claimCode} (${l10n.claimTypeLabel(c.claimType)})',
                                    ),
                                    subtitle: Text(
                                      c.claimType == 'product_replacement'
                                          ? '${l10n.tr('received_replacement')}: ${CurrencyFormatter.formatQuantity(c.resolvedQty, isBangla: isBn)} / ${CurrencyFormatter.formatQuantity(c.expectedQty, isBangla: isBn)}'
                                          : '${l10n.tr('received_refund')}: ${CurrencyFormatter.formatPoisha(c.resolvedAmountPoisha, isBangla: isBn)} / ${CurrencyFormatter.formatPoisha(c.expectedAmountPoisha, isBangla: isBn)}',
                                    ),
                                    trailing: StatusBadge.fromClaimStatus(
                                      context,
                                      c.status,
                                    ),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            ClaimDetailScreen(claimId: c.id!),
                                      ),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
        ),
        Text(
          value,
          style: TextStyle(fontWeight: FontWeight.w700, color: color),
        ),
      ],
    );
  }
}
