import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_exceptions.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/ledger_and_dashboard.dart';
import '../../models/purchase.dart';
import '../../models/supplier.dart';
import '../../providers/app_provider.dart';

class SupplierLedgerScreen extends StatefulWidget {
  const SupplierLedgerScreen({super.key, this.initialSupplierId});

  final int? initialSupplierId;

  @override
  State<SupplierLedgerScreen> createState() => _SupplierLedgerScreenState();
}

class _SupplierLedgerScreenState extends State<SupplierLedgerScreen> {
  List<Supplier> _suppliers = [];
  int? _supplierId;
  SupplierLedgerSummary? _summary;
  List<LedgerEntry> _entries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _supplierId = widget.initialSupplierId;
    _init();
  }

  Future<void> _init() async {
    final provider = context.read<AppProvider>();
    _suppliers = await provider.supplierService.getSuppliers();
    _supplierId ??= _suppliers.isNotEmpty ? _suppliers.first.id : null;
    await _loadLedger();
  }

  Future<void> _loadLedger() async {
    if (_supplierId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final provider = context.read<AppProvider>();
    final sum = await provider.ledgerService.getSupplierSummary(_supplierId!);
    final entries = await provider.ledgerService.getSupplierLedgerEntries(
      _supplierId!,
    );
    if (mounted) {
      setState(() {
        _summary = sum;
        _entries = entries;
        _loading = false;
      });
    }
  }

  Future<void> _recordPaymentDialog() async {
    if (_supplierId == null || _summary == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _RecordLedgerPaymentDialog(supplierId: _supplierId!),
    );
    if (ok == true && mounted) _loadLedger();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isBn = l10n.isBangla;
    final datePattern = context.select<AppProvider, String>(
      (p) => p.settings.dateFormat,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('supplier_ledger'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _suppliers.isEmpty
          ? EmptyStateView(
              icon: Icons.people_outline,
              message: l10n.tr('no_data'),
            )
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                DropdownButtonFormField<int>(
                  key: ValueKey('ledger_sup_$_supplierId'),
                  initialValue: _suppliers.any((s) => s.id == _supplierId)
                      ? _supplierId
                      : null,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.tr('supplier')),
                  items: _suppliers
                      .map(
                        (s) => DropdownMenuItem(
                          value: s.id,
                          child: Text(
                            s.displayTitle,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    setState(() {
                      _supplierId = v;
                      _loading = true;
                    });
                    _loadLedger();
                  },
                ),
                const SizedBox(height: 12),
                if (_summary != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          _LedgerRow(
                            label: l10n.tr('total_purchases'),
                            value: CurrencyFormatter.formatPoisha(
                              _summary!.totalPurchasesPoisha,
                              isBangla: isBn,
                            ),
                          ),
                          _LedgerRow(
                            label: l10n.tr('total_payments'),
                            value: CurrencyFormatter.formatPoisha(
                              _summary!.totalPaymentsPoisha,
                              isBangla: isBn,
                            ),
                            color: AppTheme.statusSuccess,
                          ),
                          _LedgerRow(
                            label: l10n.tr('credit_adjustments'),
                            value: CurrencyFormatter.formatPoisha(
                              _summary!.totalCreditAdjustmentsPoisha,
                              isBangla: isBn,
                            ),
                            color: AppTheme.secondaryTeal,
                          ),
                          _LedgerRow(
                            label: l10n.tr('outstanding_payable'),
                            value: CurrencyFormatter.formatPoisha(
                              _summary!.outstandingPayablePoisha,
                              isBangla: isBn,
                            ),
                            bold: true,
                            color: _summary!.outstandingPayablePoisha > 0
                                ? AppTheme.statusDanger
                                : AppTheme.statusSuccess,
                          ),
                          const Divider(height: 16),
                          _LedgerRow(
                            label: l10n.tr('total_returned_value'),
                            value: CurrencyFormatter.formatPoisha(
                              _summary!.totalReturnedValuePoisha,
                              isBangla: isBn,
                            ),
                          ),
                          _LedgerRow(
                            label: l10n.tr('total_refund_received'),
                            value: CurrencyFormatter.formatPoisha(
                              _summary!.totalRefundReceivedPoisha,
                              isBangla: isBn,
                            ),
                            color: AppTheme.statusSuccess,
                          ),
                          _LedgerRow(
                            label: l10n.tr('outstanding_refund'),
                            value: CurrencyFormatter.formatPoisha(
                              _summary!.outstandingRefundPoisha,
                              isBangla: isBn,
                            ),
                            bold: true,
                            color: _summary!.outstandingRefundPoisha > 0
                                ? AppTheme.statusWarning
                                : AppTheme.statusSuccess,
                          ),
                          _LedgerRow(
                            label: l10n.tr('replacement_outstanding'),
                            value: CurrencyFormatter.formatQuantity(
                              _summary!.outstandingReplacementQty,
                              isBangla: isBn,
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _recordPaymentDialog,
                              icon: const Icon(
                                Icons.payments_outlined,
                                size: 18,
                              ),
                              label: Text(l10n.tr('record_payment')),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                SectionHeader(title: l10n.tr('ledger_entries')),
                if (_entries.isEmpty)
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
                  ..._entries.map((e) {
                    final amountStr = e.debitPoisha != null
                        ? '${l10n.tr('debit')}: ${CurrencyFormatter.formatPoisha(e.debitPoisha!, isBangla: isBn)}'
                        : e.creditPoisha != null
                        ? '${l10n.tr('credit')}: ${CurrencyFormatter.formatPoisha(e.creditPoisha!, isBangla: isBn)}'
                        : '${l10n.tr('quantity')}: ${CurrencyFormatter.formatQuantity(e.quantity ?? 0, isBangla: isBn)}';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(
                          e.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          [
                            DateFormatter.formatDisplay(
                              e.date,
                              pattern: datePattern,
                              isBangla: isBn,
                            ),
                            if (e.paymentMethod != null)
                              l10n.paymentMethodLabel(e.paymentMethod!),
                            if (e.reference != null && e.reference!.isNotEmpty)
                              e.reference!,
                          ].join(' • '),
                        ),
                        trailing: Text(
                          amountStr,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: e.debitPoisha != null
                                ? AppTheme.secondaryTeal
                                : AppTheme.primaryNavy,
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({
    required this.label,
    required this.value,
    this.color,
    this.bold = false,
  });

  final String label;
  final String value;
  final Color? color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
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

class _RecordLedgerPaymentDialog extends StatefulWidget {
  const _RecordLedgerPaymentDialog({required this.supplierId});

  final int supplierId;

  @override
  State<_RecordLedgerPaymentDialog> createState() =>
      _RecordLedgerPaymentDialogState();
}

class _RecordLedgerPaymentDialogState
    extends State<_RecordLedgerPaymentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _amtCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _method = 'cash';
  DateTime _date = DateTime.now();
  bool _saving = false;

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
                  final p = CurrencyFormatter.parseTakaToPoisha(v ?? '');
                  if (p == null || p <= 0) {
                    return l10n.tr('err_positive_num');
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
                    initialDate: _date,
                    firstDate: DateTime(2018),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: l10n.tr('payment_date'),
                  ),
                  child: Text(DateFormatter.toIsoDate(_date)),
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
                        supplierId: widget.supplierId,
                        purchaseId: null,
                        paymentDate: DateFormatter.toIsoDate(_date),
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
