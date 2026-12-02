import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_exceptions.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/ledger_and_dashboard.dart';
import '../../models/product.dart';
import '../../providers/app_provider.dart';
import '../inventory/inventory_screen.dart';
import 'product_form_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key, required this.productId});

  final int productId;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  Product? _product;
  List<Map<String, dynamic>> _purchases = [];
  List<Map<String, dynamic>> _returns = [];
  List<InventoryMovement> _movements = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final provider = context.read<AppProvider>();
    final p = await provider.productService.getProductById(widget.productId);
    if (p == null) {
      if (mounted) Navigator.pop(context);
      return;
    }
    final purchases = await provider.purchaseService.getProductPurchaseHistory(
      widget.productId,
    );
    final returns = await provider.returnService.getProductReturnHistory(
      widget.productId,
    );
    final movements = await provider.inventoryService.getMovements(
      productId: widget.productId,
    );

    if (mounted) {
      setState(() {
        _product = p;
        _purchases = purchases;
        _returns = returns;
        _movements = movements;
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
      await provider.productService.deleteProduct(widget.productId);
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

    if (_loading || _product == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tr('product_details'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final p = _product!;
    return Scaffold(
      appBar: AppBar(
        title: Text(p.displayName(isBangla: isBn)),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: l10n.tr('stock_adjustment'),
            onPressed: () async {
              final changed = await showStockAdjustmentDialog(context, p);
              if (changed) _load();
            },
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductFormScreen(existing: p),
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
        length: 3,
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
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              p.nameEn,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          StatusBadge(
                            text: p.isLowStock
                                ? l10n.tr('low_stock')
                                : l10n.tr('in_stock'),
                            color: p.isLowStock
                                ? AppTheme.statusDanger
                                : AppTheme.statusSuccess,
                          ),
                        ],
                      ),
                      if (p.nameBn != null && p.nameBn!.isNotEmpty)
                        Text(p.nameBn!),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          Text(p.productCode),
                          if (p.sku != null && p.sku!.isNotEmpty)
                            Text('SKU: ${p.sku}'),
                          if (p.barcode != null && p.barcode!.isNotEmpty)
                            Text('${l10n.tr('barcode')}: ${p.barcode}'),
                          if (p.brand != null && p.brand!.isNotEmpty)
                            Text('${l10n.tr('brand')}: ${p.brand}'),
                        ],
                      ),
                      const Divider(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.tr('current_stock'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                                Text(
                                  '${CurrencyFormatter.formatQuantity(p.currentStock, isBangla: isBn)} ${l10n.unitLabel(p.unit)}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.tr('min_stock'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                                Text(
                                  '${CurrencyFormatter.formatQuantity(p.minStock, isBangla: isBn)} ${l10n.unitLabel(p.unit)}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            TabBar(
              tabs: [
                Tab(text: l10n.tr('purchase_history')),
                Tab(text: l10n.tr('return_history')),
                Tab(text: l10n.tr('stock_movements')),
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
                            final row = _purchases[i];
                            final qty = (row['quantity'] as num).toDouble();
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                title: Text(
                                  '${row['purchase_code']} • ${row['supplier_name']}',
                                ),
                                subtitle: Text(
                                  DateFormatter.formatDisplay(
                                    row['purchase_date'] as String,
                                    pattern: datePattern,
                                    isBangla: isBn,
                                  ),
                                ),
                                trailing: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${CurrencyFormatter.formatQuantity(qty, isBangla: isBn)} ${l10n.unitLabel(row['unit'] as String)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      CurrencyFormatter.formatPoisha(
                                        row['line_total_poisha'] as int,
                                        isBangla: isBn,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                  ],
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
                            final row = _returns[i];
                            final qty = (row['return_qty'] as num).toDouble();
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                title: Text(
                                  '${row['return_code']} • ${row['supplier_name']}',
                                ),
                                subtitle: Text(
                                  '${l10n.returnReasonLabel(row['return_reason'] as String)} • ${DateFormatter.formatDisplay(row['return_date'] as String, pattern: datePattern, isBangla: isBn)}',
                                ),
                                trailing: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${CurrencyFormatter.formatQuantity(qty, isBangla: isBn)} ${l10n.unitLabel(p.unit)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      CurrencyFormatter.formatPoisha(
                                        row['return_value_poisha'] as int,
                                        isBangla: isBn,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                  _movements.isEmpty
                      ? EmptyStateView(
                          icon: Icons.history,
                          message: l10n.tr('no_data'),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _movements.length,
                          itemBuilder: (_, i) {
                            final m = _movements[i];
                            final isPos = m.quantityDelta >= 0;
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                title: Text(m.reason ?? m.movementType),
                                subtitle: Text(
                                  '${DateFormatter.formatDisplay(m.movementDate, pattern: datePattern, isBangla: isBn)} • Bal: ${CurrencyFormatter.formatQuantity(m.balanceAfter, isBangla: isBn)}',
                                ),
                                trailing: Text(
                                  '${isPos ? '+' : ''}${CurrencyFormatter.formatQuantity(m.quantityDelta, isBangla: isBn)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: isPos
                                        ? AppTheme.statusSuccess
                                        : AppTheme.statusDanger,
                                  ),
                                ),
                              ),
                            );
                          },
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
