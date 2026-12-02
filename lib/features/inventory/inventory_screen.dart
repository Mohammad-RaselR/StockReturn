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

Future<bool> showStockAdjustmentDialog(
  BuildContext context,
  Product product,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => _StockAdjustmentDialog(product: product),
  );
  return result ?? false;
}

class _StockAdjustmentDialog extends StatefulWidget {
  const _StockAdjustmentDialog({required this.product});

  final Product product;

  @override
  State<_StockAdjustmentDialog> createState() => _StockAdjustmentDialogState();
}

class _StockAdjustmentDialogState extends State<_StockAdjustmentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _qtyCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _isAddition = true;
  bool _saving = false;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _reasonCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final l10n = AppLocalizations.of(context);
    final parsed = double.parse(
      CurrencyFormatter.toEnglishDigits(_qtyCtrl.text.trim()),
    );
    final delta = _isAddition ? parsed : -parsed;
    final provider = context.read<AppProvider>();
    try {
      await provider.inventoryService.recordManualAdjustment(
        productId: widget.product.id!,
        delta: delta,
        reason: _reasonCtrl.text.trim(),
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        movementDate: DateFormatter.toIsoDate(DateTime.now()),
      );
      provider.notifyDataChanged();
      if (mounted) Navigator.pop(context, true);
    } on BusinessRuleException catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showAppSnackBar(context, l10n.tr(e.messageKey), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final product = widget.product;

    return AlertDialog(
      title: Text(l10n.tr('stock_adjustment')),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                product.displayName(isBangla: l10n.isBangla),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                '${l10n.tr('current_stock')}: ${CurrencyFormatter.formatQuantity(product.currentStock, isBangla: l10n.isBangla)} ${l10n.unitLabel(product.unit)}',
                style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('+ Add')),
                  ButtonSegment(value: false, label: Text('- Deduct')),
                ],
                selected: {_isAddition},
                onSelectionChanged: (s) =>
                    setState(() => _isAddition = s.first),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '${l10n.tr('quantity')} *',
                ),
                validator: (v) {
                  final parsed = double.tryParse(
                    CurrencyFormatter.toEnglishDigits((v ?? '').trim()),
                  );
                  if (parsed == null || parsed <= 0) {
                    return l10n.tr('err_positive_num');
                  }
                  if (!_isAddition && parsed > product.currentStock + 0.0001) {
                    return l10n.tr('err_return_exceeds_stock');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _reasonCtrl,
                decoration: InputDecoration(
                  labelText: '${l10n.tr('adjustment_reason')} *',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? l10n.tr('err_required')
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _notesCtrl,
                decoration: InputDecoration(labelText: l10n.tr('notes')),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.tr('cancel')),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _submit,
          child: Text(l10n.tr('save')),
        ),
      ],
    );
  }
}

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _searchCtrl = TextEditingController();
  List<Product> _products = [];
  List<InventoryMovement> _movements = [];
  bool _lowStockOnly = false;
  bool _loading = true;
  int _lastVersion = -1;
  AppProvider? _provider;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = context.read<AppProvider>();
    if (_provider != p) {
      _provider?.removeListener(_onProviderChanged);
      _provider = p;
      _provider!.addListener(_onProviderChanged);
    }
    if (_provider!.dataVersion != _lastVersion) {
      _lastVersion = _provider!.dataVersion;
      _load();
    }
  }

  void _onProviderChanged() {
    if (!mounted || _provider == null) return;
    if (_provider!.dataVersion != _lastVersion) {
      _lastVersion = _provider!.dataVersion;
      _load();
    }
  }

  @override
  void dispose() {
    _provider?.removeListener(_onProviderChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final provider = _provider ?? context.read<AppProvider>();
    final products = await provider.productService.getProducts(
      query: _searchCtrl.text,
      lowStockOnly: _lowStockOnly,
    );
    final movements = await provider.inventoryService.getMovements(limit: 150);
    if (mounted) {
      setState(() {
        _products = products;
        _movements = movements;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final datePattern = context.select<AppProvider, String>(
      (p) => p.settings.dateFormat,
    );
    final l10n = AppLocalizations.of(context);
    final isBn = l10n.isBangla;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.tr('inventory')),
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: AppTheme.secondaryTeal,
            tabs: [
              Tab(text: l10n.tr('current_stock')),
              Tab(text: l10n.tr('stock_movements')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            Column(
              children: [
                SearchFilterBar(
                  controller: _searchCtrl,
                  hintText: l10n.tr('search'),
                  onChanged: (_) => _load(),
                  trailingFilter: FilterChip(
                    label: Text(l10n.tr('low_stock')),
                    selected: _lowStockOnly,
                    onSelected: (v) {
                      setState(() => _lowStockOnly = v);
                      _load();
                    },
                  ),
                ),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _products.isEmpty
                      ? EmptyStateView(
                          icon: Icons.inventory_outlined,
                          message: l10n.tr('no_data'),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: _products.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final p = _products[i];
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            p.displayName(isBangla: isBn),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${l10n.tr('min_stock')}: ${CurrencyFormatter.formatQuantity(p.minStock, isBangla: isBn)} ${l10n.unitLabel(p.unit)}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '${CurrencyFormatter.formatQuantity(p.currentStock, isBangla: isBn)} ${l10n.unitLabel(p.unit)}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: p.isLowStock
                                                ? AppTheme.statusDanger
                                                : AppTheme.statusSuccess,
                                          ),
                                        ),
                                        if (p.isLowStock) ...[
                                          const SizedBox(height: 4),
                                          StatusBadge(
                                            text: l10n.tr('low_stock'),
                                            color: AppTheme.statusDanger,
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(width: 4),
                                    IconButton(
                                      icon: const Icon(Icons.tune),
                                      tooltip: l10n.tr('stock_adjustment'),
                                      onPressed: () async {
                                        final changed =
                                            await showStockAdjustmentDialog(
                                              context,
                                              p,
                                            );
                                        if (changed) _load();
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
            _movements.isEmpty
                ? EmptyStateView(
                    icon: Icons.history,
                    message: l10n.tr('no_data'),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: _movements.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final m = _movements[i];
                      final isPos = m.quantityDelta >= 0;
                      final prodName =
                          isBn &&
                              m.productNameBn != null &&
                              m.productNameBn!.isNotEmpty
                          ? m.productNameBn!
                          : (m.productNameEn ?? '');
                      return Card(
                        child: ListTile(
                          title: Text(
                            prodName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${m.reason ?? m.movementType} • ${DateFormatter.formatDisplay(m.movementDate, pattern: datePattern, isBangla: isBn)}\nBal: ${CurrencyFormatter.formatQuantity(m.balanceAfter, isBangla: isBn)} ${m.unit != null ? l10n.unitLabel(m.unit!) : ''}',
                          ),
                          isThreeLine: true,
                          trailing: Text(
                            '${isPos ? '+' : ''}${CurrencyFormatter.formatQuantity(m.quantityDelta, isBangla: isBn)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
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
    );
  }
}
