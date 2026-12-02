import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/purchase.dart';
import '../../models/supplier.dart';
import '../../providers/app_provider.dart';
import 'purchase_detail_screen.dart';
import 'purchase_form_screen.dart';

class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  final _searchCtrl = TextEditingController();
  List<Purchase> _purchases = [];
  List<Supplier> _suppliers = [];
  int? _supplierFilter;
  DateTimeRange? _dateRange;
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
    final suppliers = await provider.supplierService.getSuppliers();
    final list = await provider.purchaseService.getPurchases(
      query: _searchCtrl.text,
      supplierId: _supplierFilter,
      startDate: _dateRange != null
          ? DateFormatter.toIsoDate(_dateRange!.start)
          : null,
      endDate: _dateRange != null
          ? DateFormatter.toIsoDate(_dateRange!.end)
          : null,
    );
    if (mounted) {
      setState(() {
        _suppliers = suppliers;
        _purchases = list;
        _loading = false;
      });
    }
  }

  Future<void> _pickFilterSheet() async {
    int? tempSupplier = _supplierFilter;
    DateTimeRange? tempRange = _dateRange;

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final l10n = AppLocalizations.of(ctx);
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.tr('filter'),
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  initialValue: tempSupplier,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.tr('supplier')),
                  items: [
                    DropdownMenuItem(value: null, child: Text(l10n.tr('all'))),
                    ..._suppliers.map(
                      (s) => DropdownMenuItem(
                        value: s.id,
                        child: Text(s.name, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (v) => setModalState(() => tempSupplier = v),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDateRangePicker(
                      context: ctx,
                      firstDate: DateTime(2018),
                      lastDate: DateTime(2100),
                      initialDateRange: tempRange,
                    );
                    if (picked != null) {
                      setModalState(() => tempRange = picked);
                    }
                  },
                  icon: const Icon(Icons.date_range),
                  label: Text(
                    tempRange == null
                        ? l10n.tr('custom_range')
                        : '${DateFormatter.toIsoDate(tempRange!.start)} → ${DateFormatter.toIsoDate(tempRange!.end)}',
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _supplierFilter = null;
                            _dateRange = null;
                          });
                          Navigator.pop(ctx);
                          _load();
                        },
                        child: Text(l10n.tr('clear')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _supplierFilter = tempSupplier;
                            _dateRange = tempRange;
                          });
                          Navigator.pop(ctx);
                          _load();
                        },
                        child: Text(l10n.tr('confirm')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final datePattern = context.select<AppProvider, String>(
      (p) => p.settings.dateFormat,
    );
    final l10n = AppLocalizations.of(context);
    final isBn = l10n.isBangla;
    final hasFilter = _supplierFilter != null || _dateRange != null;

    return Scaffold(
      body: Column(
        children: [
          SearchFilterBar(
            controller: _searchCtrl,
            hintText:
                '${l10n.tr('search')} (${l10n.tr('invoice_number')}, ${l10n.tr('supplier')})',
            onChanged: (_) => _load(),
            trailingFilter: IconButton.outlined(
              onPressed: _pickFilterSheet,
              icon: Icon(
                hasFilter ? Icons.filter_alt : Icons.filter_alt_outlined,
                color: hasFilter ? AppTheme.secondaryTeal : null,
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _purchases.isEmpty
                ? EmptyStateView(
                    icon: Icons.shopping_cart_outlined,
                    message: l10n.tr('no_data'),
                    actionLabel: l10n.tr('record_purchase'),
                    onAction: () => _openCreate(context),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _purchases.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final p = _purchases[i];
                        final due = p.outstandingPoisha;
                        return Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      PurchaseDetailScreen(purchaseId: p.id!),
                                ),
                              );
                              _load();
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${p.purchaseCode} • ${p.supplierName ?? ''}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          [
                                            DateFormatter.formatDisplay(
                                              p.purchaseDate,
                                              pattern: datePattern,
                                              isBangla: isBn,
                                            ),
                                            if (p.invoiceNumber != null &&
                                                p.invoiceNumber!.isNotEmpty)
                                              'Inv: ${p.invoiceNumber}',
                                            l10n.purchaseTypeLabel(
                                              p.purchaseType,
                                            ),
                                          ].join(' • '),
                                          style: const TextStyle(fontSize: 12),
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
                                        CurrencyFormatter.formatPoisha(
                                          p.totalAmountPoisha,
                                          isBangla: isBn,
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      if (due > 0)
                                        Text(
                                          '${l10n.tr('outstanding')}: ${CurrencyFormatter.formatPoisha(due, isBangla: isBn)}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.statusDanger,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        )
                                      else
                                        StatusBadge(
                                          text: l10n.tr('amount_paid'),
                                          color: AppTheme.statusSuccess,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreate(context),
        icon: const Icon(Icons.add),
        label: Text(l10n.tr('record_purchase')),
      ),
    );
  }

  Future<void> _openCreate(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PurchaseFormScreen()),
    );
    _load();
  }
}
