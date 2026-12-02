import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/claim.dart';
import '../../models/ledger_and_dashboard.dart';
import '../../providers/app_provider.dart';
import '../claims/claim_detail_screen.dart';
import '../claims/claims_screen.dart';
import '../products/product_form_screen.dart';
import '../products/products_screen.dart';
import '../purchases/purchase_detail_screen.dart';
import '../purchases/purchase_form_screen.dart';
import '../returns/create_return_screen.dart';
import '../returns/return_detail_screen.dart';
import '../suppliers/supplier_form_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onNavigateTab});

  final ValueChanged<int> onNavigateTab;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final l10n = AppLocalizations.of(context);
    final isBn = l10n.isBangla;
    final datePattern = provider.settings.dateFormat;
    final summary = provider.dashboardSummary;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    final summaryCards = [
      StatSummaryCard(
        label: l10n.tr('total_suppliers'),
        value: CurrencyFormatter.formatNumber(
          summary.totalSuppliers,
          isBangla: isBn,
        ),
        icon: Icons.people_outline,
        accentColor: AppTheme.primaryNavy,
        onTap: () => onNavigateTab(3),
      ),
      StatSummaryCard(
        label: l10n.tr('total_products'),
        value: CurrencyFormatter.formatNumber(
          summary.totalProducts,
          isBangla: isBn,
        ),
        icon: Icons.inventory_2_outlined,
        accentColor: AppTheme.secondaryTeal,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ProductsScreen()),
        ),
      ),
      StatSummaryCard(
        label: l10n.tr('total_purchases'),
        value: CurrencyFormatter.formatPoisha(
          summary.totalPurchasesPoisha,
          isBangla: isBn,
        ),
        icon: Icons.shopping_cart_outlined,
        accentColor: AppTheme.primaryNavy,
        onTap: () => onNavigateTab(1),
      ),
      StatSummaryCard(
        label: l10n.tr('total_returns'),
        value: CurrencyFormatter.formatPoisha(
          summary.totalReturnsPoisha,
          isBangla: isBn,
        ),
        icon: Icons.assignment_return_outlined,
        accentColor: AppTheme.statusInfo,
        onTap: () => onNavigateTab(2),
      ),
      StatSummaryCard(
        label: l10n.tr('pending_claims'),
        value: CurrencyFormatter.formatNumber(
          summary.pendingClaimsCount,
          isBangla: isBn,
        ),
        icon: Icons.pending_actions_outlined,
        accentColor: AppTheme.statusWarning,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ClaimsScreen()),
        ),
      ),
      StatSummaryCard(
        label: l10n.tr('pending_refund_amount'),
        value: CurrencyFormatter.formatPoisha(
          summary.pendingRefundPoisha,
          isBangla: isBn,
        ),
        icon: Icons.payments_outlined,
        accentColor: AppTheme.statusDanger,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const ClaimsScreen(initialClaimType: 'cash_refund'),
          ),
        ),
      ),
      StatSummaryCard(
        label: l10n.tr('pending_replacement_qty'),
        value: CurrencyFormatter.formatQuantity(
          summary.pendingReplacementQty,
          isBangla: isBn,
        ),
        icon: Icons.swap_horiz_outlined,
        accentColor: AppTheme.secondaryTeal,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                const ClaimsScreen(initialClaimType: 'product_replacement'),
          ),
        ),
      ),
    ];

    return RefreshIndicator(
      onRefresh: provider.refreshDashboard,
      child: ResponsiveConstrained(
        maxWidth: 1080,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            // Business banner
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryNavy.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.storefront_outlined,
                        color: AppTheme.primaryNavy,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            provider.settings.businessName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (provider.settings.businessAddress.isNotEmpty)
                            Text(
                              provider.settings.businessAddress,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppTheme.textMuted),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(
                      text: l10n.tr('offline_badge'),
                      color: AppTheme.secondaryTeal,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Responsive summary cards grid
            LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final crossCount = w >= 880
                    ? 4
                    : w >= 540
                    ? 3
                    : 2;
                final extent = (106 * textScale).clamp(104.0, 155.0);
                return GridView.builder(
                  itemCount: summaryCards.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossCount,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    mainAxisExtent: extent,
                  ),
                  itemBuilder: (_, i) => summaryCards[i],
                );
              },
            ),

            const SizedBox(height: 18),
            SectionHeader(title: l10n.tr('quick_actions')),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _QuickActionChip(
                  icon: Icons.person_add_alt_1_outlined,
                  label: l10n.tr('add_supplier'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SupplierFormScreen(),
                    ),
                  ),
                ),
                _QuickActionChip(
                  icon: Icons.add_box_outlined,
                  label: l10n.tr('add_product'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ProductFormScreen(),
                    ),
                  ),
                ),
                _QuickActionChip(
                  icon: Icons.add_shopping_cart_outlined,
                  label: l10n.tr('record_purchase'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PurchaseFormScreen(),
                    ),
                  ),
                ),
                _QuickActionChip(
                  icon: Icons.keyboard_return_outlined,
                  label: l10n.tr('create_return'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CreateReturnScreen(),
                    ),
                  ),
                ),
                _QuickActionChip(
                  icon: Icons.currency_exchange,
                  label: l10n.tr('record_refund'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          const ClaimsScreen(initialClaimType: 'cash_refund'),
                    ),
                  ),
                ),
                _QuickActionChip(
                  icon: Icons.repeat,
                  label: l10n.tr('record_replacement'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ClaimsScreen(
                        initialClaimType: 'product_replacement',
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),
            SectionHeader(
              title: l10n.tr('pending_supplier_claims'),
              trailing: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ClaimsScreen()),
                ),
                child: Text(l10n.tr('all')),
              ),
            ),
            if (provider.pendingClaims.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    l10n.tr('no_data'),
                    style: const TextStyle(color: AppTheme.textMuted),
                  ),
                ),
              )
            else
              ...provider.pendingClaims.map(
                (claim) => _PendingClaimCard(
                  claim: claim,
                  datePattern: datePattern,
                  isBn: isBn,
                ),
              ),

            const SizedBox(height: 20),
            SectionHeader(title: l10n.tr('recent_activity')),
            if (provider.recentActivity.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    l10n.tr('no_data'),
                    style: const TextStyle(color: AppTheme.textMuted),
                  ),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (
                      int i = 0;
                      i < provider.recentActivity.length;
                      i++
                    ) ...[
                      if (i > 0) const Divider(height: 1),
                      _RecentActivityTile(
                        item: provider.recentActivity[i],
                        datePattern: datePattern,
                        isBn: isBn,
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 18, color: AppTheme.primaryNavy),
      label: Text(label),
      onPressed: onTap,
      backgroundColor: Theme.of(context).cardColor,
      side: const BorderSide(color: AppTheme.borderSubtle),
    );
  }
}

class _PendingClaimCard extends StatelessWidget {
  const _PendingClaimCard({
    required this.claim,
    required this.datePattern,
    required this.isBn,
  });

  final Claim claim;
  final String datePattern;
  final bool isBn;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final daysPending = DateFormatter.daysBetween(
      claim.returnDate ?? claim.createdAt,
      DateTime.now(),
    );
    final outstandingDisplay = claim.claimType == 'product_replacement'
        ? '${CurrencyFormatter.formatQuantity(claim.outstandingQty, isBangla: isBn)} ${l10n.tr('quantity')}'
        : CurrencyFormatter.formatPoisha(
            claim.outstandingAmountPoisha,
            isBangla: isBn,
          );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ClaimDetailScreen(claimId: claim.id!),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        claim.supplierName ?? claim.claimCode,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (claim.productDisplay(isBangla: isBn).isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            claim.productDisplay(isBangla: isBn),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            l10n.claimTypeLabel(claim.claimType),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          Text(
                            '• ${DateFormatter.formatDisplay(claim.returnDate ?? claim.createdAt, pattern: datePattern, isBangla: isBn)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          Text(
                            '• ${CurrencyFormatter.formatNumber(daysPending, isBangla: isBn)} ${l10n.tr('days')}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.statusWarning,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      outstandingDisplay,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.statusDanger,
                      ),
                    ),
                    const SizedBox(height: 4),
                    StatusBadge.fromClaimStatus(context, claim.status),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentActivityTile extends StatelessWidget {
  const _RecentActivityTile({
    required this.item,
    required this.datePattern,
    required this.isBn,
  });

  final RecentActivityItem item;
  final String datePattern;
  final bool isBn;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final IconData icon;
    final Color color;
    final String typeLabel;
    switch (item.type) {
      case 'purchase':
        icon = Icons.shopping_cart_outlined;
        color = AppTheme.primaryNavy;
        typeLabel = l10n.tr('purchases');
      case 'return':
        icon = Icons.assignment_return_outlined;
        color = AppTheme.statusWarning;
        typeLabel = l10n.tr('returns');
      case 'refund':
        icon = Icons.payments_outlined;
        color = AppTheme.statusSuccess;
        typeLabel = l10n.tr('refund');
      default:
        icon = Icons.swap_horiz_outlined;
        color = AppTheme.secondaryTeal;
        typeLabel = l10n.tr('replacement');
    }

    final trailingText = item.amountPoisha != null
        ? CurrencyFormatter.formatPoisha(item.amountPoisha!, isBangla: isBn)
        : (item.quantity != null
              ? CurrencyFormatter.formatQuantity(item.quantity!, isBangla: isBn)
              : '');

    return ListTile(
      dense: true,
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: color.withValues(alpha: 0.12),
        child: Icon(icon, size: 18, color: color),
      ),
      title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '$typeLabel • ${DateFormatter.formatDisplay(item.date, pattern: datePattern, isBangla: isBn)}',
      ),
      trailing: Text(
        trailingText,
        style: TextStyle(fontWeight: FontWeight.w700, color: color),
      ),
      onTap: () {
        if (item.type == 'purchase') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  PurchaseDetailScreen(purchaseId: item.referenceId),
            ),
          );
        } else if (item.type == 'return') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ReturnDetailScreen(returnId: item.referenceId),
            ),
          );
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ClaimDetailScreen(claimId: item.referenceId),
            ),
          );
        }
      },
    );
  }
}
