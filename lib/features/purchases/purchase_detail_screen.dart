import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_exceptions.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/purchase.dart';
import '../../providers/app_provider.dart';
import '../returns/create_return_screen.dart';
import 'purchase_form_screen.dart';

class PurchaseDetailScreen extends StatefulWidget {
  const PurchaseDetailScreen({super.key, required this.purchaseId});

  final int purchaseId;

  @override
  State<PurchaseDetailScreen> createState() => _PurchaseDetailScreenState();
}

class _PurchaseDetailScreenState extends State<PurchaseDetailScreen> {
  Purchase? _purchase;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final provider = context.read<AppProvider>();
    final p = await provider.purchaseService.getPurchaseById(widget.purchaseId);
    if (p == null) {
      if (mounted) Navigator.pop(context);
      return;
    }
    if (mounted) {
      setState(() {
        _purchase = p;
        _loading = false;
      });
    }
  }

  Future<void> _recordPaymentDialog() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _RecordPurchasePaymentDialog(purchase: _purchase!),
    );
    if (saved == true && mounted) _load();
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
      await provider.purchaseService.deletePurchase(widget.purchaseId);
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

    if (_loading || _purchase == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tr('purchase_details'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final p = _purchase!;
    final canReturn = p.items.any((i) => i.eligibleReturnQty > 0);

    return Scaffold(
      appBar: AppBar(
        title: Text(p.purchaseCode),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PurchaseFormScreen(existing: p),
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
                    p.supplierName ?? '',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${l10n.tr('purchase_date')}: ${DateFormatter.formatDisplay(p.purchaseDate, pattern: datePattern, isBangla: isBn)}',
                  ),
                  if (p.invoiceNumber != null && p.invoiceNumber!.isNotEmpty)
                    Text('${l10n.tr('invoice_number')}: ${p.invoiceNumber}'),
                  if (p.mushakReference != null &&
                      p.mushakReference!.isNotEmpty)
                    Text(
                      '${l10n.tr('mushak_reference')}: ${p.mushakReference}',
                    ),
                  Text(
                    '${l10n.tr('purchase_type')}: ${l10n.purchaseTypeLabel(p.purchaseType)}',
                  ),
                  const Divider(height: 18),
                  _AmountRow(
                    label: l10n.tr('total_amount'),
                    value: CurrencyFormatter.formatPoisha(
                      p.totalAmountPoisha,
                      isBangla: isBn,
                    ),
                    bold: true,
                  ),
                  _AmountRow(
                    label: l10n.tr('amount_paid'),
                    value: CurrencyFormatter.formatPoisha(
                      p.paidAmountPoisha,
                      isBangla: isBn,
                    ),
                    color: AppTheme.statusSuccess,
                  ),
                  if (p.creditAdjustedPoisha > 0)
                    _AmountRow(
                      label: l10n.tr('credit_adjustments'),
                      value: CurrencyFormatter.formatPoisha(
                        p.creditAdjustedPoisha,
                        isBangla: isBn,
                      ),
                      color: AppTheme.secondaryTeal,
                    ),
                  _AmountRow(
                    label: l10n.tr('outstanding_payable'),
                    value: CurrencyFormatter.formatPoisha(
                      p.outstandingPoisha,
                      isBangla: isBn,
                    ),
                    bold: true,
                    color: p.outstandingPoisha > 0
                        ? AppTheme.statusDanger
                        : AppTheme.statusSuccess,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (p.outstandingPoisha > 0)
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _recordPaymentDialog,
                            icon: const Icon(Icons.payments_outlined, size: 18),
                            label: Text(l10n.tr('record_payment')),
                          ),
                        ),
                      if (p.outstandingPoisha > 0 && canReturn)
                        const SizedBox(width: 8),
                      if (canReturn)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CreateReturnScreen(
                                    initialSupplierId: p.supplierId,
                                    initialPurchaseId: p.id,
                                  ),
                                ),
                              );
                              _load();
                            },
                            icon: const Icon(
                              Icons.assignment_return_outlined,
                              size: 18,
                            ),
                            label: Text(l10n.tr('create_return')),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SectionHeader(title: l10n.tr('products')),
          ...p.items.map(
            (item) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  item.productDisplayName(isBangla: isBn),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${CurrencyFormatter.formatQuantity(item.quantity, isBangla: isBn)} ${l10n.unitLabel(item.unit)} × ${CurrencyFormatter.formatPoisha(item.unitPricePoisha, isBangla: isBn)}'
                  '${item.returnedQty > 0 ? '\n${l10n.tr('previously_returned')}: ${CurrencyFormatter.formatQuantity(item.returnedQty, isBangla: isBn)}' : ''}',
                ),
                trailing: Text(
                  CurrencyFormatter.formatPoisha(
                    item.lineTotalPoisha,
                    isBangla: isBn,
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SectionHeader(title: l10n.tr('payments')),
          if (p.payments.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  l10n.tr('no_data'),
                  style: const TextStyle(color: AppTheme.textMuted),
                ),
              ),
            )
          else
            ...p.payments.map(
              (pay) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    '${l10n.paymentMethodLabel(pay.paymentMethod)} • ${DateFormatter.formatDisplay(pay.paymentDate, pattern: datePattern, isBangla: isBn)}',
                  ),
                  subtitle: pay.referenceNumber != null
                      ? Text(
                          '${l10n.tr('reference_number')}: ${pay.referenceNumber}',
                        )
                      : null,
                  trailing: Text(
                    CurrencyFormatter.formatPoisha(
                      pay.amountPoisha,
                      isBangla: isBn,
                    ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.statusSuccess,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.color,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordPurchasePaymentDialog extends StatefulWidget {
  const _RecordPurchasePaymentDialog({required this.purchase});

  final Purchase purchase;

  @override
  State<_RecordPurchasePaymentDialog> createState() =>
      _RecordPurchasePaymentDialogState();
}

class _RecordPurchasePaymentDialogState
    extends State<_RecordPurchasePaymentDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amtCtrl;
  final _refCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _method = 'cash';
  DateTime _payDate = DateTime.now();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amtCtrl = TextEditingController(
      text: CurrencyFormatter.poishaToInputString(
        widget.purchase.outstandingPoisha,
      ),
    );
  }

  @override
  void dispose() {
    _amtCtrl.dispose();
    _refCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = widget.purchase;

    return AlertDialog(
      title: Text(l10n.tr('record_payment')),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _amtCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '${l10n.tr('total_amount')} *',
                ),
                validator: (v) {
                  final poisha = CurrencyFormatter.parseTakaToPoisha(v ?? '');
                  if (poisha == null || poisha <= 0) {
                    return l10n.tr('err_positive_num');
                  }
                  if (poisha > p.outstandingPoisha) {
                    return l10n.tr('err_payment_exceeds');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _method,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l10n.tr('payment_method'),
                ),
                items: AppConstants.paymentMethods
                    .map(
                      (m) => DropdownMenuItem(
                        value: m,
                        child: Text(
                          l10n.paymentMethodLabel(m),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _method = v);
                },
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _payDate,
                    firstDate: DateTime(2018),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) setState(() => _payDate = picked);
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: l10n.tr('payment_date'),
                  ),
                  child: Text(DateFormatter.toIsoDate(_payDate)),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _refCtrl,
                decoration: InputDecoration(
                  labelText: l10n.tr('reference_number'),
                ),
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
          onPressed: _saving
              ? null
              : () async {
                  if (!_formKey.currentState!.validate()) return;
                  setState(() => _saving = true);
                  final poisha = CurrencyFormatter.parseTakaToPoisha(
                    _amtCtrl.text,
                  )!;
                  final provider = context.read<AppProvider>();
                  try {
                    await provider.purchaseService.recordPayment(
                      PurchasePayment(
                        supplierId: p.supplierId,
                        purchaseId: p.id,
                        paymentDate: DateFormatter.toIsoDate(_payDate),
                        amountPoisha: poisha,
                        paymentMethod: _method,
                        referenceNumber: _refCtrl.text.trim().isEmpty
                            ? null
                            : _refCtrl.text.trim(),
                        notes: _notesCtrl.text.trim().isEmpty
                            ? null
                            : _notesCtrl.text.trim(),
                        createdAt: DateTime.now().toIso8601String(),
                      ),
                    );
                    provider.notifyDataChanged();
                    if (context.mounted) Navigator.pop(context, true);
                  } on BusinessRuleException catch (e) {
                    if (context.mounted) {
                      setState(() => _saving = false);
                      showAppSnackBar(
                        context,
                        l10n.tr(e.messageKey),
                        isError: true,
                      );
                    }
                  }
                },
          child: Text(l10n.tr('save')),
        ),
      ],
    );
  }
}
