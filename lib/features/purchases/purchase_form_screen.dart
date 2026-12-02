import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_exceptions.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/product.dart';
import '../../models/purchase.dart';
import '../../models/supplier.dart';
import '../../providers/app_provider.dart';

class PurchaseFormScreen extends StatefulWidget {
  const PurchaseFormScreen({super.key, this.existing});

  final Purchase? existing;

  @override
  State<PurchaseFormScreen> createState() => _PurchaseFormScreenState();
}

class _PurchaseFormScreenState extends State<PurchaseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _invoiceCtrl = TextEditingController();
  final _mushakCtrl = TextEditingController();
  final _discountCtrl = TextEditingController(text: '0');
  final _vatPercentCtrl = TextEditingController(text: '0');
  final _vatAmountCtrl = TextEditingController(text: '0');
  final _initialPaidCtrl = TextEditingController(text: '0');
  final _payRefCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  List<Supplier> _suppliers = [];
  List<Product> _products = [];
  int? _supplierId;
  DateTime _purchaseDate = DateTime.now();
  String _purchaseType = 'cash';
  String _paymentMethod = 'cash';
  List<PurchaseItem> _items = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _supplierId = e.supplierId;
      _purchaseDate = DateTime.tryParse(e.purchaseDate) ?? DateTime.now();
      _invoiceCtrl.text = e.invoiceNumber ?? '';
      _mushakCtrl.text = e.mushakReference ?? '';
      _purchaseType = e.purchaseType;
      _paymentMethod = e.paymentMethod;
      _discountCtrl.text = CurrencyFormatter.poishaToInputString(
        e.discountPoisha,
      );
      _vatPercentCtrl.text = CurrencyFormatter.formatQuantity(e.vatPercent);
      _vatAmountCtrl.text = CurrencyFormatter.poishaToInputString(
        e.vatAmountPoisha,
      );
      _notesCtrl.text = e.notes ?? '';
      _items = List<PurchaseItem>.from(e.items);
    }
    _loadData();
  }

  Future<void> _loadData() async {
    final provider = context.read<AppProvider>();
    final suppliers = await provider.supplierService.getSuppliers();
    final products = await provider.productService.getProducts();
    if (mounted) {
      setState(() {
        _suppliers = suppliers;
        _products = products;
        _supplierId ??= suppliers.isNotEmpty ? suppliers.first.id : null;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _invoiceCtrl.dispose();
    _mushakCtrl.dispose();
    _discountCtrl.dispose();
    _vatPercentCtrl.dispose();
    _vatAmountCtrl.dispose();
    _initialPaidCtrl.dispose();
    _payRefCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  int get _subtotalPoisha =>
      _items.fold(0, (sum, item) => sum + item.lineTotalPoisha);

  int get _discountPoisha =>
      CurrencyFormatter.parseTakaToPoisha(_discountCtrl.text) ?? 0;

  double get _vatPercent =>
      double.tryParse(
        CurrencyFormatter.toEnglishDigits(_vatPercentCtrl.text.trim()),
      ) ??
      0;

  int get _vatAmountPoisha {
    final manual =
        CurrencyFormatter.parseTakaToPoisha(_vatAmountCtrl.text) ?? 0;
    if (manual > 0) return manual;
    if (_vatPercent > 0) {
      final net = (_subtotalPoisha - _discountPoisha).clamp(0, _subtotalPoisha);
      return (net * _vatPercent / 100.0).round();
    }
    return 0;
  }

  int get _totalPoisha => (_subtotalPoisha - _discountPoisha + _vatAmountPoisha)
      .clamp(0, 999999999999);

  Future<void> _addItemDialog() async {
    final l10n = AppLocalizations.of(context);
    if (_products.isEmpty) {
      showAppSnackBar(context, l10n.tr('no_data'), isError: true);
      return;
    }

    final item = await showDialog<PurchaseItem>(
      context: context,
      builder: (_) => _AddPurchaseItemDialog(products: _products),
    );

    if (item != null && mounted) {
      setState(() {
        _items.add(item);
        if (_purchaseType == 'cash' && widget.existing == null) {
          _initialPaidCtrl.text = CurrencyFormatter.poishaToInputString(
            _totalPoisha,
          );
        }
      });
    }
  }

  void _syncCashPaidIfNeeded() {
    if (_purchaseType == 'cash' && widget.existing == null) {
      _initialPaidCtrl.text = CurrencyFormatter.poishaToInputString(
        _totalPoisha,
      );
    }
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (!_formKey.currentState!.validate()) return;
    if (_supplierId == null) {
      showAppSnackBar(context, l10n.tr('err_required'), isError: true);
      return;
    }
    if (_items.isEmpty) {
      showAppSnackBar(context, l10n.tr('err_select_items'), isError: true);
      return;
    }

    int initialPaid = 0;
    if (widget.existing == null) {
      if (_purchaseType == 'cash') {
        initialPaid = _totalPoisha;
      } else if (_purchaseType == 'partial' || _purchaseType == 'other') {
        initialPaid =
            CurrencyFormatter.parseTakaToPoisha(_initialPaidCtrl.text) ?? 0;
      }
      if (initialPaid > _totalPoisha) {
        showAppSnackBar(context, l10n.tr('err_payment_exceeds'), isError: true);
        return;
      }
    }

    setState(() => _saving = true);
    final provider = context.read<AppProvider>();
    final now = DateTime.now().toIso8601String();
    final e = widget.existing;

    final purchase = Purchase(
      id: e?.id,
      purchaseCode: e?.purchaseCode ?? '',
      supplierId: _supplierId!,
      purchaseDate: DateFormatter.toIsoDate(_purchaseDate),
      invoiceNumber: _invoiceCtrl.text.trim().isEmpty
          ? null
          : _invoiceCtrl.text.trim(),
      mushakReference: _mushakCtrl.text.trim().isEmpty
          ? null
          : _mushakCtrl.text.trim(),
      purchaseType: _purchaseType,
      paymentMethod: _paymentMethod,
      subtotalPoisha: _subtotalPoisha,
      discountPoisha: _discountPoisha,
      vatPercent: _vatPercent,
      vatAmountPoisha: _vatAmountPoisha,
      totalAmountPoisha: _totalPoisha,
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      createdAt: e?.createdAt ?? now,
      updatedAt: now,
    );

    try {
      if (e == null) {
        await provider.purchaseService.createPurchase(
          purchase: purchase,
          items: _items,
          initialPaidPoisha: initialPaid,
          paymentReference: _payRefCtrl.text.trim().isEmpty
              ? null
              : _payRefCtrl.text.trim(),
        );
      } else {
        await provider.purchaseService.updatePurchase(
          purchase: purchase,
          newItems: _items,
        );
      }
      provider.notifyDataChanged();
      if (mounted) Navigator.pop(context, true);
    } on BusinessRuleException catch (err) {
      if (mounted) {
        showAppSnackBar(
          context,
          err.detail != null
              ? '${l10n.tr(err.messageKey)} (${err.detail})'
              : l10n.tr(err.messageKey),
          isError: true,
        );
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
    final isEdit = widget.existing != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEdit ? l10n.tr('edit_purchase') : l10n.tr('record_purchase'),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  DropdownButtonFormField<int>(
                    key: ValueKey('pur_sup_$_supplierId'),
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
                    onChanged: (v) => setState(() => _supplierId = v),
                    validator: (v) =>
                        v == null ? l10n.tr('err_required') : null,
                  ),
                  const SizedBox(height: 12),
                  AdaptiveFieldRow(
                    first: InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _purchaseDate,
                          firstDate: DateTime(2018),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          setState(() => _purchaseDate = picked);
                        }
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: l10n.tr('purchase_date'),
                          suffixIcon: const Icon(
                            Icons.calendar_today,
                            size: 18,
                          ),
                        ),
                        child: Text(
                          DateFormatter.formatDateTime(
                            _purchaseDate,
                            pattern: datePattern,
                            isBangla: isBn,
                          ),
                        ),
                      ),
                    ),
                    second: TextFormField(
                      controller: _invoiceCtrl,
                      decoration: InputDecoration(
                        labelText: l10n.tr('invoice_number'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  AdaptiveFieldRow(
                    first: DropdownButtonFormField<String>(
                      key: ValueKey('pur_type_$_purchaseType'),
                      initialValue: _purchaseType,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: l10n.tr('purchase_type'),
                      ),
                      items: AppConstants.purchaseTypes
                          .map(
                            (t) => DropdownMenuItem(
                              value: t,
                              child: Text(
                                l10n.purchaseTypeLabel(t),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _purchaseType = v;
                            if (v == 'cash' && !isEdit) {
                              _initialPaidCtrl.text =
                                  CurrencyFormatter.poishaToInputString(
                                    _totalPoisha,
                                  );
                            } else if (v == 'credit' && !isEdit) {
                              _initialPaidCtrl.text = '0';
                            }
                          });
                        }
                      },
                    ),
                    second: DropdownButtonFormField<String>(
                      key: ValueKey('pur_pm_$_paymentMethod'),
                      initialValue: _paymentMethod,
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
                        if (v != null) setState(() => _paymentMethod = v);
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionHeader(
                    title: l10n.tr('products'),
                    trailing: ElevatedButton.icon(
                      onPressed: _addItemDialog,
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(l10n.tr('add_item')),
                    ),
                  ),
                  if (_items.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          l10n.tr('err_select_items'),
                          style: const TextStyle(color: AppTheme.textMuted),
                        ),
                      ),
                    )
                  else
                    ..._items.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final item = entry.value;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(
                            item.productDisplayName(isBangla: isBn),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${CurrencyFormatter.formatQuantity(item.quantity, isBangla: isBn)} ${l10n.unitLabel(item.unit)} × ${CurrencyFormatter.formatPoisha(item.unitPricePoisha, isBangla: isBn)}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                CurrencyFormatter.formatPoisha(
                                  item.lineTotalPoisha,
                                  isBangla: isBn,
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (item.returnedQty <= 0)
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: AppTheme.statusDanger,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _items.removeAt(idx);
                                      _syncCashPaidIfNeeded();
                                    });
                                  },
                                ),
                            ],
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 12),
                  AdaptiveFieldRow(
                    first: TextFormField(
                      controller: _discountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: l10n.tr('discount'),
                      ),
                      onChanged: (_) => setState(_syncCashPaidIfNeeded),
                    ),
                    second: TextFormField(
                      controller: _vatPercentCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: l10n.tr('vat_percent'),
                      ),
                      onChanged: (_) => setState(_syncCashPaidIfNeeded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  AdaptiveFieldRow(
                    first: TextFormField(
                      controller: _vatAmountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: l10n.tr('vat_amount'),
                      ),
                      onChanged: (_) => setState(_syncCashPaidIfNeeded),
                    ),
                    second: TextFormField(
                      controller: _mushakCtrl,
                      decoration: InputDecoration(
                        labelText: l10n.tr('mushak_reference'),
                      ),
                    ),
                  ),
                  if (!isEdit && _purchaseType != 'credit') ...[
                    const SizedBox(height: 12),
                    AdaptiveFieldRow(
                      first: TextFormField(
                        controller: _initialPaidCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: l10n.tr('initial_payment'),
                        ),
                      ),
                      second: TextFormField(
                        controller: _payRefCtrl,
                        decoration: InputDecoration(
                          labelText: l10n.tr('reference_number'),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(labelText: l10n.tr('notes')),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    color: AppTheme.primaryNavy.withValues(alpha: 0.06),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.tr('total_amount'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            CurrencyFormatter.formatPoisha(
                              _totalPoisha,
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
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(l10n.tr('save')),
                  ),
                ],
              ),
            ),
    );
  }
}

class _AddPurchaseItemDialog extends StatefulWidget {
  const _AddPurchaseItemDialog({required this.products});

  final List<Product> products;

  @override
  State<_AddPurchaseItemDialog> createState() => _AddPurchaseItemDialogState();
}

class _AddPurchaseItemDialogState extends State<_AddPurchaseItemDialog> {
  final _formKey = GlobalKey<FormState>();
  final _qtyCtrl = TextEditingController(text: '1');
  final _priceCtrl = TextEditingController();
  final _discCtrl = TextEditingController(text: '0');
  late Product _selectedProduct;

  @override
  void initState() {
    super.initState();
    _selectedProduct = widget.products.first;
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _discCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.tr('add_item')),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<Product>(
                initialValue: _selectedProduct,
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.tr('products')),
                items: widget.products
                    .map(
                      (p) => DropdownMenuItem(
                        value: p,
                        child: Text(
                          '${p.displayName(isBangla: l10n.isBangla)} (${l10n.unitLabel(p.unit)})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (p) {
                  if (p != null) setState(() => _selectedProduct = p);
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText:
                      '${l10n.tr('quantity')} (${l10n.unitLabel(_selectedProduct.unit)}) *',
                ),
                validator: (v) {
                  final d = double.tryParse(
                    CurrencyFormatter.toEnglishDigits((v ?? '').trim()),
                  );
                  if (d == null || d <= 0) return l10n.tr('err_positive_num');
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _priceCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '${l10n.tr('purchase_price')} *',
                ),
                validator: (v) {
                  final p = CurrencyFormatter.parseTakaToPoisha(v ?? '');
                  if (p == null || p <= 0) return l10n.tr('err_positive_num');
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _discCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(labelText: l10n.tr('discount')),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.tr('cancel')),
        ),
        ElevatedButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            final qty = double.parse(
              CurrencyFormatter.toEnglishDigits(_qtyCtrl.text.trim()),
            );
            final pricePoisha = CurrencyFormatter.parseTakaToPoisha(
              _priceCtrl.text,
            )!;
            final discPoisha =
                CurrencyFormatter.parseTakaToPoisha(_discCtrl.text) ?? 0;
            final lineTotal = PurchaseItem.computeLineTotal(
              quantity: qty,
              unitPricePoisha: pricePoisha,
              discountPoisha: discPoisha,
            );
            Navigator.pop(
              context,
              PurchaseItem(
                productId: _selectedProduct.id!,
                productNameEn: _selectedProduct.nameEn,
                productNameBn: _selectedProduct.nameBn,
                quantity: qty,
                unit: _selectedProduct.unit,
                unitPricePoisha: pricePoisha,
                discountPoisha: discPoisha,
                lineTotalPoisha: lineTotal,
              ),
            );
          },
          child: Text(l10n.tr('add_item')),
        ),
      ],
    );
  }
}
