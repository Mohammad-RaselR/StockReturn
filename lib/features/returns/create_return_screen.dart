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
import '../../models/return_model.dart';
import '../../models/supplier.dart';
import '../../providers/app_provider.dart';

class CreateReturnScreen extends StatefulWidget {
  const CreateReturnScreen({
    super.key,
    this.initialSupplierId,
    this.initialPurchaseId,
  });

  final int? initialSupplierId;
  final int? initialPurchaseId;

  @override
  State<CreateReturnScreen> createState() => _CreateReturnScreenState();
}

class _CreateReturnScreenState extends State<CreateReturnScreen> {
  final _notesCtrl = TextEditingController();
  final _invoiceRefCtrl = TextEditingController();

  List<Supplier> _suppliers = [];
  List<Purchase> _supplierPurchases = [];
  Purchase? _selectedPurchase;
  int? _supplierId;
  int? _purchaseId;
  DateTime _returnDate = DateTime.now();
  String _reason = 'damaged';
  String _claimType = 'cash_refund';

  // purchaseItemId -> return qty controller
  final Map<int, TextEditingController> _qtyCtrls = {};
  final Map<int, TextEditingController> _condCtrls = {};
  final Map<int, double> _stockByProduct = {};

  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _supplierId = widget.initialSupplierId;
    _purchaseId = widget.initialPurchaseId;
    _initLoad();
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    _invoiceRefCtrl.dispose();
    for (final c in _qtyCtrls.values) {
      c.dispose();
    }
    for (final c in _condCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _initLoad() async {
    final provider = context.read<AppProvider>();
    final suppliers = await provider.supplierService.getSuppliers();
    final products = await provider.productService.getProducts();
    for (final p in products) {
      if (p.id != null) _stockByProduct[p.id!] = p.currentStock;
    }

    _suppliers = suppliers;
    _supplierId ??= suppliers.isNotEmpty ? suppliers.first.id : null;
    if (_supplierId != null) {
      await _loadPurchasesForSupplier(
        _supplierId!,
        preferredPurchaseId: _purchaseId,
      );
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadPurchasesForSupplier(
    int supplierId, {
    int? preferredPurchaseId,
  }) async {
    final provider = context.read<AppProvider>();
    final list = await provider.purchaseService.getPurchases(
      supplierId: supplierId,
    );
    _supplierPurchases = list;

    int? nextPid = preferredPurchaseId;
    if (nextPid == null || !list.any((p) => p.id == nextPid)) {
      nextPid = list.isNotEmpty ? list.first.id : null;
    }
    _purchaseId = nextPid;
    await _loadPurchaseDetail(nextPid);
  }

  Future<void> _loadPurchaseDetail(int? purchaseId) async {
    for (final c in _qtyCtrls.values) {
      c.dispose();
    }
    for (final c in _condCtrls.values) {
      c.dispose();
    }
    _qtyCtrls.clear();
    _condCtrls.clear();

    if (purchaseId == null) {
      _selectedPurchase = null;
      return;
    }
    final provider = context.read<AppProvider>();
    final detail = await provider.purchaseService.getPurchaseById(purchaseId);
    _selectedPurchase = detail;
    if (detail != null) {
      _invoiceRefCtrl.text = detail.invoiceNumber ?? '';
      for (final item in detail.items) {
        if (item.id != null) {
          _qtyCtrls[item.id!] = TextEditingController(text: '0');
          _condCtrls[item.id!] = TextEditingController();
        }
      }
    }
  }

  int get _computedReturnValuePoisha {
    if (_selectedPurchase == null) return 0;
    int total = 0;
    for (final item in _selectedPurchase!.items) {
      final qty =
          double.tryParse(
            CurrencyFormatter.toEnglishDigits(
              _qtyCtrls[item.id]?.text.trim() ?? '0',
            ),
          ) ??
          0;
      if (qty > 0 && item.quantity > 0) {
        total += (item.lineTotalPoisha * qty / item.quantity).round();
      }
    }
    return total;
  }

  double get _computedReturnQty {
    if (_selectedPurchase == null) return 0;
    double total = 0;
    for (final item in _selectedPurchase!.items) {
      final qty =
          double.tryParse(
            CurrencyFormatter.toEnglishDigits(
              _qtyCtrls[item.id]?.text.trim() ?? '0',
            ),
          ) ??
          0;
      if (qty > 0) total += qty;
    }
    return total;
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (_supplierId == null || _selectedPurchase == null) {
      showAppSnackBar(context, l10n.tr('err_required'), isError: true);
      return;
    }

    final returnItems = <ReturnItem>[];
    for (final item in _selectedPurchase!.items) {
      final rawQty = CurrencyFormatter.toEnglishDigits(
        _qtyCtrls[item.id]?.text.trim() ?? '0',
      );
      final qty = double.tryParse(rawQty) ?? 0;
      if (qty < 0) {
        showAppSnackBar(context, l10n.tr('err_non_negative'), isError: true);
        return;
      }
      if (qty == 0) continue;
      if (qty > item.eligibleReturnQty + 0.0001) {
        showAppSnackBar(
          context,
          l10n.tr('err_return_exceeds_eligible'),
          isError: true,
        );
        return;
      }
      final availStock = _stockByProduct[item.productId] ?? 0;
      if (qty > availStock + 0.0001) {
        showAppSnackBar(
          context,
          l10n.tr('err_return_exceeds_stock'),
          isError: true,
        );
        return;
      }

      final val = (item.lineTotalPoisha * qty / item.quantity).round();
      final unitPoisha = (item.lineTotalPoisha / item.quantity).round();
      returnItems.add(
        ReturnItem(
          purchaseItemId: item.id!,
          productId: item.productId,
          purchasedQty: item.quantity,
          previouslyReturnedQty: item.returnedQty,
          returnQty: qty,
          unitPricePoisha: unitPoisha,
          returnValuePoisha: val,
          conditionNote: _condCtrls[item.id]?.text.trim().isEmpty == true
              ? null
              : _condCtrls[item.id]?.text.trim(),
        ),
      );
    }

    if (returnItems.isEmpty) {
      showAppSnackBar(context, l10n.tr('err_select_items'), isError: true);
      return;
    }

    setState(() => _saving = true);
    final provider = context.read<AppProvider>();
    try {
      await provider.returnService.createReturn(
        supplierId: _supplierId!,
        purchaseId: _selectedPurchase!.id!,
        invoiceReference: _invoiceRefCtrl.text.trim().isEmpty
            ? null
            : _invoiceRefCtrl.text.trim(),
        returnDate: DateFormatter.toIsoDate(_returnDate),
        returnReason: _reason,
        claimType: _claimType,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        items: returnItems,
      );
      provider.notifyDataChanged();
      if (mounted) Navigator.pop(context, true);
    } on BusinessRuleException catch (e) {
      if (mounted) {
        showAppSnackBar(context, l10n.tr(e.messageKey), isError: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isBn = l10n.isBangla;
    final datePattern = context.select<AppProvider, String>(
      (p) => p.settings.dateFormat,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('create_return'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                // 1. Select Supplier
                DropdownButtonFormField<int>(
                  key: ValueKey('ret_sup_$_supplierId'),
                  initialValue: _suppliers.any((s) => s.id == _supplierId)
                      ? _supplierId
                      : null,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: '${l10n.tr('supplier')} *',
                  ),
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
                  onChanged: (v) async {
                    if (v == null) return;
                    setState(() {
                      _supplierId = v;
                      _loading = true;
                    });
                    await _loadPurchasesForSupplier(v);
                    if (mounted) setState(() => _loading = false);
                  },
                ),
                const SizedBox(height: 12),

                // 2. Select Original Purchase
                DropdownButtonFormField<int>(
                  key: ValueKey('ret_pur_$_purchaseId'),
                  initialValue:
                      _supplierPurchases.any((p) => p.id == _purchaseId)
                      ? _purchaseId
                      : null,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: '${l10n.tr('original_purchase')} *',
                  ),
                  items: _supplierPurchases
                      .map(
                        (p) => DropdownMenuItem(
                          value: p.id,
                          child: Text(
                            '${p.purchaseCode} • ${DateFormatter.formatDisplay(p.purchaseDate, pattern: datePattern, isBangla: isBn)} (${CurrencyFormatter.formatPoisha(p.totalAmountPoisha, isBangla: isBn)})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) async {
                    setState(() => _purchaseId = v);
                    await _loadPurchaseDetail(v);
                    if (mounted) setState(() {});
                  },
                ),
                const SizedBox(height: 12),

                AdaptiveFieldRow(
                  first: InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _returnDate,
                        firstDate: DateTime(2018),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        setState(() => _returnDate = picked);
                      }
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: l10n.tr('return_date'),
                        suffixIcon: const Icon(Icons.calendar_today, size: 18),
                      ),
                      child: Text(
                        DateFormatter.formatDateTime(
                          _returnDate,
                          pattern: datePattern,
                          isBangla: isBn,
                        ),
                      ),
                    ),
                  ),
                  second: TextFormField(
                    controller: _invoiceRefCtrl,
                    decoration: InputDecoration(
                      labelText: l10n.tr('invoice_number'),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                AdaptiveFieldRow(
                  first: DropdownButtonFormField<String>(
                    initialValue: _reason,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: '${l10n.tr('return_reason')} *',
                    ),
                    items: AppConstants.returnReasons
                        .map(
                          (r) => DropdownMenuItem(
                            value: r,
                            child: Text(
                              l10n.returnReasonLabel(r),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _reason = v);
                    },
                  ),
                  second: DropdownButtonFormField<String>(
                    initialValue: _claimType,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: '${l10n.tr('claim_type')} *',
                    ),
                    items: AppConstants.claimTypes
                        .map(
                          (c) => DropdownMenuItem(
                            value: c,
                            child: Text(
                              l10n.claimTypeLabel(c),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _claimType = v);
                    },
                  ),
                ),
                const SizedBox(height: 16),

                // 3. Purchased items & return quantities
                SectionHeader(title: l10n.tr('products')),
                if (_selectedPurchase == null ||
                    _selectedPurchase!.items.isEmpty)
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
                  ..._selectedPurchase!.items.map((item) {
                    final eligible = item.eligibleReturnQty;
                    final stock = _stockByProduct[item.productId] ?? 0;
                    final maxReturnable = eligible < stock ? eligible : stock;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.productDisplayName(isBangla: isBn),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 10,
                              children: [
                                Text(
                                  '${l10n.tr('purchased_qty')}: ${CurrencyFormatter.formatQuantity(item.quantity, isBangla: isBn)} ${l10n.unitLabel(item.unit)}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                Text(
                                  '${l10n.tr('previously_returned')}: ${CurrencyFormatter.formatQuantity(item.returnedQty, isBangla: isBn)}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                Text(
                                  '${l10n.tr('eligible_qty')}: ${CurrencyFormatter.formatQuantity(eligible, isBangla: isBn)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: eligible > 0
                                        ? AppTheme.secondaryTeal
                                        : AppTheme.textMuted,
                                  ),
                                ),
                                Text(
                                  '${l10n.tr('current_stock')}: ${CurrencyFormatter.formatQuantity(stock, isBangla: isBn)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            AdaptiveFieldRow(
                              first: TextField(
                                controller: _qtyCtrls[item.id],
                                enabled: maxReturnable > 0,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: InputDecoration(
                                  labelText: l10n.tr('return_qty'),
                                  isDense: true,
                                  suffixIcon: maxReturnable > 0
                                      ? TextButton(
                                          onPressed: () {
                                            _qtyCtrls[item.id]?.text =
                                                CurrencyFormatter.formatQuantity(
                                                  maxReturnable,
                                                );
                                            setState(() {});
                                          },
                                          child: const Text('MAX'),
                                        )
                                      : null,
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                              second: TextField(
                                controller: _condCtrls[item.id],
                                enabled: maxReturnable > 0,
                                decoration: InputDecoration(
                                  labelText: l10n.tr('condition_note'),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),

                const SizedBox(height: 8),
                TextFormField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(labelText: l10n.tr('notes')),
                ),
                const SizedBox(height: 12),
                Card(
                  color: AppTheme.primaryNavy.withValues(alpha: 0.06),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.tr('return_value'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${l10n.tr('return_qty')}: ${CurrencyFormatter.formatQuantity(_computedReturnQty, isBangla: isBn)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          CurrencyFormatter.formatPoisha(
                            _computedReturnValuePoisha,
                            isBangla: isBn,
                          ),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: const Icon(Icons.check_circle_outline),
                  label: Text(l10n.tr('confirm')),
                ),
              ],
            ),
    );
  }
}
