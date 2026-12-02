import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_exceptions.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/claim.dart';
import '../../models/purchase.dart';
import '../../models/return_model.dart';
import '../../providers/app_provider.dart';

class ClaimDetailScreen extends StatefulWidget {
  const ClaimDetailScreen({super.key, required this.claimId});

  final int claimId;

  @override
  State<ClaimDetailScreen> createState() => _ClaimDetailScreenState();
}

class _ClaimDetailScreenState extends State<ClaimDetailScreen> {
  Claim? _claim;
  List<ReturnItem> _returnItems = [];
  List<Purchase> _supplierPurchases = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final provider = context.read<AppProvider>();
    final claim = await provider.claimService.getClaimById(widget.claimId);
    if (claim == null) {
      if (mounted) Navigator.pop(context);
      return;
    }
    final rItems = await provider.claimService.getReturnItemsForClaim(
      widget.claimId,
    );
    final purchases = await provider.purchaseService.getPurchases(
      supplierId: claim.supplierId,
    );
    if (mounted) {
      setState(() {
        _claim = claim;
        _returnItems = rItems;
        _supplierPurchases = purchases
            .where((p) => p.outstandingPoisha > 0)
            .toList();
        _loading = false;
      });
    }
  }

  Future<void> _recordRefundDialog() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _RecordRefundDialog(claim: _claim!),
    );
    if (ok == true && mounted) _load();
  }

  Future<void> _recordReplacementDialog() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _RecordReplacementDialog(claim: _claim!),
    );
    if (ok == true && mounted) _load();
  }

  Future<void> _recordCreditAdjustmentDialog() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _RecordCreditAdjustmentDialog(
        claim: _claim!,
        supplierPurchases: _supplierPurchases,
      ),
    );
    if (ok == true && mounted) _load();
  }

  Future<void> _updateStatusDialog() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _UpdateClaimStatusDialog(claim: _claim!),
    );
    if (ok == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isBn = l10n.isBangla;
    final datePattern = context.select<AppProvider, String>(
      (p) => p.settings.dateFormat,
    );

    if (_loading || _claim == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tr('claims'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final c = _claim!;
    final isRepl = c.claimType == 'product_replacement';
    final isCredit = c.claimType == 'credit_adjustment';
    final canResolve = !c.isClosed;

    return Scaffold(
      appBar: AppBar(
        title: Text(c.claimCode),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: _updateStatusDialog,
          ),
        ],
      ),
      body: ResponsiveConstrained(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            c.supplierName ?? '',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge.fromClaimStatus(context, c.status),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${l10n.tr('returns')}: ${c.returnCode ?? ''} • ${l10n.claimTypeLabel(c.claimType)}',
                    ),
                    if (c.returnDate != null)
                      Text(
                        '${l10n.tr('return_date')}: ${DateFormatter.formatDisplay(c.returnDate!, pattern: datePattern, isBangla: isBn)}',
                      ),
                    const Divider(height: 18),
                    if (isRepl) ...[
                      _ClaimRow(
                        label: l10n.tr('expected_replacement'),
                        value: CurrencyFormatter.formatQuantity(
                          c.expectedQty,
                          isBangla: isBn,
                        ),
                      ),
                      _ClaimRow(
                        label: l10n.tr('received_replacement'),
                        value: CurrencyFormatter.formatQuantity(
                          c.resolvedQty,
                          isBangla: isBn,
                        ),
                        color: AppTheme.statusSuccess,
                      ),
                      _ClaimRow(
                        label: l10n.tr('outstanding_replacement'),
                        value: CurrencyFormatter.formatQuantity(
                          c.outstandingQty,
                          isBangla: isBn,
                        ),
                        color: c.outstandingQty > 0
                            ? AppTheme.statusDanger
                            : AppTheme.statusSuccess,
                        bold: true,
                      ),
                    ] else ...[
                      _ClaimRow(
                        label: isCredit
                            ? l10n.tr('expected_credit')
                            : l10n.tr('expected_refund'),
                        value: CurrencyFormatter.formatPoisha(
                          c.expectedAmountPoisha,
                          isBangla: isBn,
                        ),
                      ),
                      _ClaimRow(
                        label: isCredit
                            ? l10n.tr('adjusted_credit')
                            : l10n.tr('received_refund'),
                        value: CurrencyFormatter.formatPoisha(
                          c.resolvedAmountPoisha,
                          isBangla: isBn,
                        ),
                        color: AppTheme.statusSuccess,
                      ),
                      _ClaimRow(
                        label: isCredit
                            ? l10n.tr('outstanding_credit')
                            : l10n.tr('outstanding_refund'),
                        value: CurrencyFormatter.formatPoisha(
                          c.outstandingAmountPoisha,
                          isBangla: isBn,
                        ),
                        color: c.outstandingAmountPoisha > 0
                            ? AppTheme.statusDanger
                            : AppTheme.statusSuccess,
                        bold: true,
                      ),
                    ],
                    if (canResolve) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (c.claimType == 'cash_refund' ||
                              c.claimType == 'pending_decision')
                            ElevatedButton.icon(
                              onPressed: c.outstandingAmountPoisha > 0
                                  ? _recordRefundDialog
                                  : null,
                              icon: const Icon(
                                Icons.payments_outlined,
                                size: 18,
                              ),
                              label: Text(l10n.tr('record_refund')),
                            ),
                          if (c.claimType == 'product_replacement' ||
                              c.claimType == 'pending_decision')
                            ElevatedButton.icon(
                              onPressed: c.outstandingQty > 0
                                  ? _recordReplacementDialog
                                  : null,
                              icon: const Icon(Icons.swap_horiz, size: 18),
                              label: Text(l10n.tr('record_replacement')),
                            ),
                          if (c.claimType == 'credit_adjustment' ||
                              c.claimType == 'pending_decision')
                            OutlinedButton.icon(
                              onPressed: c.outstandingAmountPoisha > 0
                                  ? _recordCreditAdjustmentDialog
                                  : null,
                              icon: const Icon(Icons.receipt_long, size: 18),
                              label: Text(l10n.tr('record_credit_adjustment')),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (_returnItems.isNotEmpty) ...[
              const SizedBox(height: 16),
              SectionHeader(title: l10n.tr('products')),
              ..._returnItems.map(
                (ri) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(ri.productDisplayName(isBangla: isBn)),
                    subtitle: Text(
                      '${l10n.tr('return_qty')}: ${CurrencyFormatter.formatQuantity(ri.returnQty, isBangla: isBn)} ${ri.unit != null ? l10n.unitLabel(ri.unit!) : ''}',
                    ),
                    trailing: Text(
                      CurrencyFormatter.formatPoisha(
                        ri.returnValuePoisha,
                        isBangla: isBn,
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            SectionHeader(title: l10n.tr('refunds_replacements')),
            if (c.resolutions.isEmpty)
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
              ...c.resolutions.map((res) {
                final String valueText;
                final String titleText;
                if (res.resolutionType == 'replacement') {
                  titleText = l10n.tr('replacement');
                  valueText =
                      '+${CurrencyFormatter.formatQuantity(res.quantity, isBangla: isBn)}';
                } else if (res.resolutionType == 'credit_adjustment') {
                  titleText = l10n.tr('credit_adjustment');
                  valueText = CurrencyFormatter.formatPoisha(
                    res.amountPoisha,
                    isBangla: isBn,
                  );
                } else {
                  titleText =
                      '${l10n.tr('refund')} (${l10n.paymentMethodLabel(res.paymentMethod ?? 'cash')})';
                  valueText = CurrencyFormatter.formatPoisha(
                    res.amountPoisha,
                    isBangla: isBn,
                  );
                }
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      titleText,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      [
                        DateFormatter.formatDisplay(
                          res.resolutionDate,
                          pattern: datePattern,
                          isBangla: isBn,
                        ),
                        if (res.referenceNumber != null)
                          'Ref: ${res.referenceNumber}',
                        if (res.notes != null) res.notes!,
                      ].join(' • '),
                    ),
                    trailing: Text(
                      valueText,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.statusSuccess,
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _ClaimRow extends StatelessWidget {
  const _ClaimRow({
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

class _RecordRefundDialog extends StatefulWidget {
  const _RecordRefundDialog({required this.claim});

  final Claim claim;

  @override
  State<_RecordRefundDialog> createState() => _RecordRefundDialogState();
}

class _RecordRefundDialogState extends State<_RecordRefundDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amtCtrl;
  final _refCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _method = 'bkash';
  DateTime _date = DateTime.now();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amtCtrl = TextEditingController(
      text: CurrencyFormatter.poishaToInputString(
        widget.claim.outstandingAmountPoisha,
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
    final c = widget.claim;
    return AlertDialog(
      title: Text(l10n.tr('record_refund')),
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
                  labelText: '${l10n.tr('refund_amount')} *',
                ),
                validator: (v) {
                  final poisha = CurrencyFormatter.parseTakaToPoisha(v ?? '');
                  if (poisha == null || poisha <= 0) {
                    return l10n.tr('err_positive_num');
                  }
                  if (poisha > c.outstandingAmountPoisha) {
                    return l10n.tr('err_refund_exceeds');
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
                    labelText: l10n.tr('refund_date'),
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
                    await provider.claimService.recordRefund(
                      claimId: c.id!,
                      amountPoisha: poisha,
                      refundDate: DateFormatter.toIsoDate(_date),
                      paymentMethod: _method,
                      referenceNumber: _refCtrl.text.trim().isEmpty
                          ? null
                          : _refCtrl.text.trim(),
                      notes: _notesCtrl.text.trim().isEmpty
                          ? null
                          : _notesCtrl.text.trim(),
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

class _RecordReplacementDialog extends StatefulWidget {
  const _RecordReplacementDialog({required this.claim});

  final Claim claim;

  @override
  State<_RecordReplacementDialog> createState() =>
      _RecordReplacementDialogState();
}

class _RecordReplacementDialogState extends State<_RecordReplacementDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _qtyCtrl;
  final _notesCtrl = TextEditingController();
  DateTime _date = DateTime.now();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _qtyCtrl = TextEditingController(
      text: CurrencyFormatter.formatQuantity(widget.claim.outstandingQty),
    );
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = widget.claim;
    return AlertDialog(
      title: Text(l10n.tr('record_replacement')),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '${l10n.tr('qty_received')} *',
                ),
                validator: (v) {
                  final d = double.tryParse(
                    CurrencyFormatter.toEnglishDigits((v ?? '').trim()),
                  );
                  if (d == null || d <= 0) {
                    return l10n.tr('err_positive_num');
                  }
                  if (d > c.outstandingQty + 0.0001) {
                    return l10n.tr('err_replacement_exceeds');
                  }
                  return null;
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
                    labelText: l10n.tr('date_received'),
                  ),
                  child: Text(DateFormatter.toIsoDate(_date)),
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
                  final qty = double.parse(
                    CurrencyFormatter.toEnglishDigits(_qtyCtrl.text.trim()),
                  );
                  final provider = context.read<AppProvider>();
                  try {
                    await provider.claimService.recordReplacement(
                      claimId: c.id!,
                      quantityReceived: qty,
                      dateReceived: DateFormatter.toIsoDate(_date),
                      notes: _notesCtrl.text.trim().isEmpty
                          ? null
                          : _notesCtrl.text.trim(),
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

class _RecordCreditAdjustmentDialog extends StatefulWidget {
  const _RecordCreditAdjustmentDialog({
    required this.claim,
    required this.supplierPurchases,
  });

  final Claim claim;
  final List<Purchase> supplierPurchases;

  @override
  State<_RecordCreditAdjustmentDialog> createState() =>
      _RecordCreditAdjustmentDialogState();
}

class _RecordCreditAdjustmentDialogState
    extends State<_RecordCreditAdjustmentDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amtCtrl;
  final _refCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  int? _relatedPurchaseId;
  DateTime _date = DateTime.now();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amtCtrl = TextEditingController(
      text: CurrencyFormatter.poishaToInputString(
        widget.claim.outstandingAmountPoisha,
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
    final c = widget.claim;
    return AlertDialog(
      title: Text(l10n.tr('record_credit_adjustment')),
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
                  labelText: '${l10n.tr('credit_amount')} *',
                ),
                validator: (v) {
                  final poisha = CurrencyFormatter.parseTakaToPoisha(v ?? '');
                  if (poisha == null || poisha <= 0) {
                    return l10n.tr('err_positive_num');
                  }
                  if (poisha > c.outstandingAmountPoisha) {
                    return l10n.tr('err_credit_exceeds');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int?>(
                initialValue: _relatedPurchaseId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l10n.tr('related_purchase'),
                ),
                items: [
                  DropdownMenuItem(value: null, child: Text(l10n.tr('all'))),
                  ...widget.supplierPurchases.map(
                    (p) => DropdownMenuItem(
                      value: p.id,
                      child: Text(
                        '${p.purchaseCode} (Due: ${CurrencyFormatter.formatPoisha(p.outstandingPoisha)})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _relatedPurchaseId = v),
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
                    labelText: l10n.tr('adjustment_date'),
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
                    await provider.claimService.recordCreditAdjustment(
                      claimId: c.id!,
                      amountPoisha: poisha,
                      adjustmentDate: DateFormatter.toIsoDate(_date),
                      relatedPurchaseId: _relatedPurchaseId,
                      referenceNumber: _refCtrl.text.trim().isEmpty
                          ? null
                          : _refCtrl.text.trim(),
                      notes: _notesCtrl.text.trim().isEmpty
                          ? null
                          : _notesCtrl.text.trim(),
                    );
                    provider.notifyDataChanged();
                    if (context.mounted) Navigator.pop(context, true);
                  } on BusinessRuleException catch (e) {
                    if (context.mounted) {
                      setState(() => _saving = false);
                      showAppSnackBar(
                        context,
                        e.detail ?? l10n.tr(e.messageKey),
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

class _UpdateClaimStatusDialog extends StatefulWidget {
  const _UpdateClaimStatusDialog({required this.claim});

  final Claim claim;

  @override
  State<_UpdateClaimStatusDialog> createState() =>
      _UpdateClaimStatusDialogState();
}

class _UpdateClaimStatusDialogState extends State<_UpdateClaimStatusDialog> {
  late String _selectedStatus;
  late String _selectedType;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.claim.status;
    _selectedType = widget.claim.claimType;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.tr('claim_status')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _selectedType,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.tr('claim_type')),
            items: AppConstants.claimTypes
                .map(
                  (t) => DropdownMenuItem(
                    value: t,
                    child: Text(
                      l10n.claimTypeLabel(t),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _selectedType = v);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _selectedStatus,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.tr('claim_status')),
            items: AppConstants.claimStatuses
                .map(
                  (s) => DropdownMenuItem(
                    value: s,
                    child: Text(
                      l10n.claimStatusLabel(s),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _selectedStatus = v);
            },
          ),
        ],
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
                  setState(() => _saving = true);
                  final provider = context.read<AppProvider>();
                  await provider.claimService.updateClaimDetails(
                    claimId: widget.claim.id!,
                    status: _selectedStatus,
                    claimType: _selectedType,
                  );
                  provider.notifyDataChanged();
                  if (context.mounted) Navigator.pop(context, true);
                },
          child: Text(l10n.tr('save')),
        ),
      ],
    );
  }
}
