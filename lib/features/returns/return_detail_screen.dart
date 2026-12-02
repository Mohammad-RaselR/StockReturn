import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/claim.dart';
import '../../models/return_model.dart';
import '../../providers/app_provider.dart';
import '../claims/claim_detail_screen.dart';

class ReturnDetailScreen extends StatefulWidget {
  const ReturnDetailScreen({super.key, required this.returnId});

  final int returnId;

  @override
  State<ReturnDetailScreen> createState() => _ReturnDetailScreenState();
}

class _ReturnDetailScreenState extends State<ReturnDetailScreen> {
  ReturnOrder? _order;
  Claim? _claim;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final detail = await context
        .read<AppProvider>()
        .returnService
        .getReturnDetail(widget.returnId);
    if (detail == null) {
      if (mounted) Navigator.pop(context);
      return;
    }
    if (mounted) {
      setState(() {
        _order = detail.order;
        _claim = detail.claim;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isBn = l10n.isBangla;
    final datePattern = context.select<AppProvider, String>(
      (p) => p.settings.dateFormat,
    );

    if (_loading || _order == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tr('return_details'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final r = _order!;
    return Scaffold(
      appBar: AppBar(title: Text(r.returnCode)),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.supplierName ?? '',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${l10n.tr('original_purchase')}: ${r.purchaseCode ?? ''}',
                  ),
                  Text(
                    '${l10n.tr('return_date')}: ${DateFormatter.formatDisplay(r.returnDate, pattern: datePattern, isBangla: isBn)}',
                  ),
                  Text(
                    '${l10n.tr('return_reason')}: ${l10n.returnReasonLabel(r.returnReason)}',
                  ),
                  Text(
                    '${l10n.tr('claim_type')}: ${l10n.claimTypeLabel(r.claimType)}',
                  ),
                  if (r.notes != null && r.notes!.isNotEmpty)
                    Text('${l10n.tr('notes')}: ${r.notes}'),
                  const Divider(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.tr('return_value'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        CurrencyFormatter.formatPoisha(
                          r.totalReturnValuePoisha,
                          isBangla: isBn,
                        ),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primaryNavy,
                        ),
                      ),
                    ],
                  ),
                  if (_claim != null) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  ClaimDetailScreen(claimId: _claim!.id!),
                            ),
                          );
                          _load();
                        },
                        icon: const Icon(
                          Icons.assignment_turned_in_outlined,
                          size: 18,
                        ),
                        label: Text(
                          '${l10n.tr('claims')}: ${_claim!.claimCode} (${l10n.claimStatusLabel(_claim!.status)})',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SectionHeader(title: l10n.tr('products')),
          ...r.items.map(
            (item) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  item.productDisplayName(isBangla: isBn),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${l10n.tr('return_qty')}: ${CurrencyFormatter.formatQuantity(item.returnQty, isBangla: isBn)} ${item.unit != null ? l10n.unitLabel(item.unit!) : ''}'
                  '${item.conditionNote != null ? '\n${item.conditionNote}' : ''}',
                ),
                trailing: Text(
                  CurrencyFormatter.formatPoisha(
                    item.returnValuePoisha,
                    isBangla: isBn,
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
