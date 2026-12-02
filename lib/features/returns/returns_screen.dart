import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/return_model.dart';
import '../../models/supplier.dart';
import '../../providers/app_provider.dart';
import 'create_return_screen.dart';
import 'return_detail_screen.dart';

class ReturnsScreen extends StatefulWidget {
  const ReturnsScreen({super.key});

  @override
  State<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends State<ReturnsScreen> {
  final _searchCtrl = TextEditingController();
  List<ReturnOrder> _returns = [];
  List<Supplier> _suppliers = [];
  int? _supplierFilter;
  String? _reasonFilter;
  String? _claimTypeFilter;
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
    final list = await provider.returnService.getReturns(
      query: _searchCtrl.text,
      supplierId: _supplierFilter,
      reason: _reasonFilter,
      claimType: _claimTypeFilter,
    );
    if (mounted) {
      setState(() {
        _suppliers = suppliers;
        _returns = list;
        _loading = false;
      });
    }
  }

  Future<void> _openFilterSheet() async {
    int? sup = _supplierFilter;
    String? rsn = _reasonFilter;
    String? ctype = _claimTypeFilter;

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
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
                  initialValue: sup,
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
                  onChanged: (v) => setModal(() => sup = v),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: rsn,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.tr('return_reason'),
                  ),
                  items: [
                    DropdownMenuItem(value: null, child: Text(l10n.tr('all'))),
                    ...AppConstants.returnReasons.map(
                      (r) => DropdownMenuItem(
                        value: r,
                        child: Text(
                          l10n.returnReasonLabel(r),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) => setModal(() => rsn = v),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: ctype,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.tr('claim_type')),
                  items: [
                    DropdownMenuItem(value: null, child: Text(l10n.tr('all'))),
                    ...AppConstants.claimTypes.map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(
                          l10n.claimTypeLabel(c),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) => setModal(() => ctype = v),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _supplierFilter = null;
                            _reasonFilter = null;
                            _claimTypeFilter = null;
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
                            _supplierFilter = sup;
                            _reasonFilter = rsn;
                            _claimTypeFilter = ctype;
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
    final hasFilter =
        _supplierFilter != null ||
        _reasonFilter != null ||
        _claimTypeFilter != null;

    return Scaffold(
      body: Column(
        children: [
          SearchFilterBar(
            controller: _searchCtrl,
            hintText:
                '${l10n.tr('search')} (${l10n.tr('returns')}, ${l10n.tr('supplier')})',
            onChanged: (_) => _load(),
            trailingFilter: IconButton.outlined(
              onPressed: _openFilterSheet,
              icon: Icon(
                hasFilter ? Icons.filter_alt : Icons.filter_alt_outlined,
                color: hasFilter ? AppTheme.secondaryTeal : null,
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _returns.isEmpty
                ? EmptyStateView(
                    icon: Icons.assignment_return_outlined,
                    message: l10n.tr('no_data'),
                    actionLabel: l10n.tr('create_return'),
                    onAction: () => _openCreate(context),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _returns.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final r = _returns[i];
                        return Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ReturnDetailScreen(returnId: r.id!),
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
                                          '${r.returnCode} • ${r.supplierName ?? ''}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${l10n.returnReasonLabel(r.returnReason)} • ${l10n.claimTypeLabel(r.claimType)}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                        Text(
                                          '${DateFormatter.formatDisplay(r.returnDate, pattern: datePattern, isBangla: isBn)} • ${r.purchaseCode ?? ''}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.textMuted,
                                          ),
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
                                          r.totalReturnValuePoisha,
                                          isBangla: isBn,
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      if (r.claimStatus != null) ...[
                                        const SizedBox(height: 4),
                                        StatusBadge.fromClaimStatus(
                                          context,
                                          r.claimStatus!,
                                        ),
                                      ],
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
        icon: const Icon(Icons.keyboard_return),
        label: Text(l10n.tr('create_return')),
      ),
    );
  }

  Future<void> _openCreate(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreateReturnScreen()),
    );
    _load();
  }
}
