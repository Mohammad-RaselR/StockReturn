import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/claim.dart';
import '../../providers/app_provider.dart';
import 'claim_detail_screen.dart';

class ClaimsScreen extends StatefulWidget {
  const ClaimsScreen({super.key, this.initialClaimType});

  final String? initialClaimType;

  @override
  State<ClaimsScreen> createState() => _ClaimsScreenState();
}

class _ClaimsScreenState extends State<ClaimsScreen> {
  final _searchCtrl = TextEditingController();
  List<Claim> _claims = [];
  String? _statusFilter;
  String? _claimTypeFilter;
  bool _loading = true;
  int _lastVersion = -1;
  AppProvider? _provider;

  @override
  void initState() {
    super.initState();
    _claimTypeFilter = widget.initialClaimType;
  }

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
    final list = await provider.claimService.getClaims(
      query: _searchCtrl.text,
      status: _statusFilter,
      claimType: _claimTypeFilter,
    );
    if (mounted) {
      setState(() {
        _claims = list;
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

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('claims'))),
      body: Column(
        children: [
          SearchFilterBar(
            controller: _searchCtrl,
            hintText: l10n.tr('search'),
            onChanged: (_) => _load(),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(l10n.tr('all')),
                    selected: _claimTypeFilter == null && _statusFilter == null,
                    onSelected: (_) {
                      setState(() {
                        _claimTypeFilter = null;
                        _statusFilter = null;
                      });
                      _load();
                    },
                  ),
                ),
                ...AppConstants.claimTypes.map(
                  (ct) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(l10n.claimTypeLabel(ct)),
                      selected: _claimTypeFilter == ct,
                      onSelected: (_) {
                        setState(
                          () => _claimTypeFilter = _claimTypeFilter == ct
                              ? null
                              : ct,
                        );
                        _load();
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _claims.isEmpty
                ? EmptyStateView(
                    icon: Icons.assignment_turned_in_outlined,
                    message: l10n.tr('no_data'),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _claims.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final c = _claims[i];
                        final isRepl = c.claimType == 'product_replacement';
                        final outstandingStr = isRepl
                            ? CurrencyFormatter.formatQuantity(
                                c.outstandingQty,
                                isBangla: isBn,
                              )
                            : CurrencyFormatter.formatPoisha(
                                c.outstandingAmountPoisha,
                                isBangla: isBn,
                              );
                        return Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ClaimDetailScreen(claimId: c.id!),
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
                                          '${c.claimCode} • ${c.supplierName ?? ''}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (c
                                            .productDisplay(isBangla: isBn)
                                            .isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 2,
                                            ),
                                            child: Text(
                                              c.productDisplay(isBangla: isBn),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        Text(
                                          '${l10n.claimTypeLabel(c.claimType)} • ${DateFormatter.formatDisplay(c.returnDate ?? c.createdAt, pattern: datePattern, isBangla: isBn)}',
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
                                        '${l10n.tr('outstanding')}: $outstandingStr',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                          color: c.isClosed
                                              ? AppTheme.statusSuccess
                                              : AppTheme.statusDanger,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      StatusBadge.fromClaimStatus(
                                        context,
                                        c.status,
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
    );
  }
}
