import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../claims/claims_screen.dart';
import '../inventory/inventory_screen.dart';
import '../ledger/supplier_ledger_screen.dart';
import '../products/products_screen.dart';
import '../reports/reports_screen.dart';
import 'settings_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final items = [
      (
        icon: Icons.inventory_2_outlined,
        title: l10n.tr('products'),
        screen: const ProductsScreen(),
      ),
      (
        icon: Icons.warehouse_outlined,
        title: l10n.tr('inventory'),
        screen: const InventoryScreen(),
      ),
      (
        icon: Icons.assignment_turned_in_outlined,
        title: l10n.tr('claims'),
        screen: const ClaimsScreen(),
      ),
      (
        icon: Icons.account_balance_wallet_outlined,
        title: l10n.tr('supplier_ledger'),
        screen: const SupplierLedgerScreen(),
      ),
      (
        icon: Icons.bar_chart_outlined,
        title: l10n.tr('reports'),
        screen: const ReportsScreen(),
      ),
      (
        icon: Icons.settings_outlined,
        title: l10n.tr('settings'),
        screen: const SettingsScreen(),
      ),
    ];

    return ResponsiveConstrained(
      maxWidth: 960,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 580;
          if (isWide) {
            final crossCount = constraints.maxWidth >= 820 ? 3 : 2;
            return GridView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: items.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossCount,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 82,
              ),
              itemBuilder: (ctx, i) {
                final item = items[i];
                return Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => item.screen),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryNavy.withValues(
                                alpha: 0.08,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(item.icon, color: AppTheme.primaryNavy),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (ctx, i) {
              final item = items[i];
              return Card(
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryNavy.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(item.icon, color: AppTheme.primaryNavy),
                  ),
                  title: Text(
                    item.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => item.screen),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
