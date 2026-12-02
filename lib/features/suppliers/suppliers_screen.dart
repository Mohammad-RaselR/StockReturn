import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/supplier.dart';
import '../../providers/app_provider.dart';
import 'supplier_detail_screen.dart';
import 'supplier_form_screen.dart';

class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({super.key});

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  final _searchCtrl = TextEditingController();
  List<Supplier> _suppliers = [];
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
    final items = await provider.supplierService.getSuppliers(
      query: _searchCtrl.text,
    );
    if (mounted) {
      setState(() {
        _suppliers = items;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      body: Column(
        children: [
          SearchFilterBar(
            controller: _searchCtrl,
            hintText:
                '${l10n.tr('search')} (${l10n.tr('supplier_name')}, ${l10n.tr('mobile_number')})',
            onChanged: (_) => _load(),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _suppliers.isEmpty
                ? EmptyStateView(
                    icon: Icons.people_outline,
                    message: l10n.tr('no_data'),
                    actionLabel: l10n.tr('add_supplier'),
                    onAction: () => _openForm(context),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _suppliers.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final s = _suppliers[i];
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppTheme.primaryNavy.withValues(
                                alpha: 0.1,
                              ),
                              child: Text(
                                s.name.isNotEmpty
                                    ? s.name[0].toUpperCase()
                                    : 'S',
                                style: const TextStyle(
                                  color: AppTheme.primaryNavy,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            title: Text(
                              s.displayTitle,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (s.phone != null &&
                                    s.phone!.trim().isNotEmpty)
                                  Text(s.phone!),
                                if (s.locationSummary.isNotEmpty)
                                  Text(
                                    s.locationSummary,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                              ],
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      SupplierDetailScreen(supplierId: s.id!),
                                ),
                              );
                              _load();
                            },
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: Text(l10n.tr('add_supplier')),
      ),
    );
  }

  Future<void> _openForm(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SupplierFormScreen()),
    );
    _load();
  }
}
