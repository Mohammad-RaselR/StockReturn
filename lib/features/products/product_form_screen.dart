import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/product.dart';
import '../../providers/app_provider.dart';

class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.existing});

  final Product? existing;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameEnCtrl;
  late final TextEditingController _nameBnCtrl;
  late final TextEditingController _skuCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _minStockCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _customUnitCtrl;

  List<CategoryModel> _categories = [];
  List<String> _units = [];
  int? _categoryId;
  String _selectedUnit = 'piece';
  bool _useCustomUnit = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameEnCtrl = TextEditingController(text: e?.nameEn ?? '');
    _nameBnCtrl = TextEditingController(text: e?.nameBn ?? '');
    _skuCtrl = TextEditingController(text: e?.sku ?? '');
    _barcodeCtrl = TextEditingController(text: e?.barcode ?? '');
    _brandCtrl = TextEditingController(text: e?.brand ?? '');
    _minStockCtrl = TextEditingController(
      text: e != null ? CurrencyFormatter.formatQuantity(e.minStock) : '0',
    );
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _customUnitCtrl = TextEditingController();
    _categoryId = e?.categoryId;
    if (e != null) _selectedUnit = e.unit;
    _loadMeta();
  }

  Future<void> _loadMeta() async {
    final provider = context.read<AppProvider>();
    final cats = await provider.productService.getCategories();
    final units = await provider.productService.getAvailableUnits();
    if (mounted) {
      setState(() {
        _categories = cats;
        _units = units;
        if (_categoryId == null && cats.isNotEmpty) {
          _categoryId = cats.first.id;
        }
        if (!_units.contains(_selectedUnit)) {
          _units.add(_selectedUnit);
        }
      });
    }
  }

  @override
  void dispose() {
    _nameEnCtrl.dispose();
    _nameBnCtrl.dispose();
    _skuCtrl.dispose();
    _barcodeCtrl.dispose();
    _brandCtrl.dispose();
    _minStockCtrl.dispose();
    _descCtrl.dispose();
    _customUnitCtrl.dispose();
    super.dispose();
  }

  Future<void> _addCustomCategory() async {
    final created = await showDialog<CategoryModel>(
      context: context,
      builder: (_) => const _AddCustomCategoryDialog(),
    );

    if (created != null && mounted) {
      await _loadMeta();
      setState(() => _categoryId = created.id);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final provider = context.read<AppProvider>();
    final now = DateTime.now().toIso8601String();
    final e = widget.existing;
    final unit = _useCustomUnit ? _customUnitCtrl.text.trim() : _selectedUnit;
    final minStock =
        double.tryParse(
          CurrencyFormatter.toEnglishDigits(_minStockCtrl.text.trim()),
        ) ??
        0;

    String? opt(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();

    final product = Product(
      id: e?.id,
      productCode: e?.productCode ?? '',
      nameEn: _nameEnCtrl.text.trim(),
      nameBn: opt(_nameBnCtrl),
      sku: opt(_skuCtrl),
      barcode: opt(_barcodeCtrl),
      categoryId: _categoryId,
      brand: opt(_brandCtrl),
      unit: unit,
      minStock: minStock,
      currentStock: e?.currentStock ?? 0,
      description: opt(_descCtrl),
      createdAt: e?.createdAt ?? now,
      updatedAt: now,
    );

    try {
      if (e == null) {
        await provider.productService.createProduct(product);
      } else {
        await provider.productService.updateProduct(product);
      }
      provider.notifyDataChanged();
      if (mounted) Navigator.pop(context, true);
    } catch (err) {
      if (mounted) showAppSnackBar(context, err.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isBn = l10n.isBangla;
    final isEdit = widget.existing != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? l10n.tr('edit_product') : l10n.tr('add_product')),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            TextFormField(
              controller: _nameEnCtrl,
              decoration: InputDecoration(
                labelText: '${l10n.tr('product_name_en')} *',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? l10n.tr('err_required')
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameBnCtrl,
              decoration: InputDecoration(
                labelText: l10n.tr('product_name_bn'),
              ),
            ),
            const SizedBox(height: 12),
            AdaptiveFieldRow(
              first: TextFormField(
                controller: _skuCtrl,
                decoration: InputDecoration(labelText: l10n.tr('sku')),
              ),
              second: TextFormField(
                controller: _barcodeCtrl,
                decoration: InputDecoration(labelText: l10n.tr('barcode')),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('prod_cat_$_categoryId'),
                    initialValue: _categories.any((c) => c.id == _categoryId)
                        ? _categoryId
                        : null,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l10n.tr('category')),
                    items: _categories
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(
                              c.displayName(isBangla: isBn),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _categoryId = v),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: l10n.tr('add_custom_category'),
                  onPressed: _addCustomCategory,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _brandCtrl,
              decoration: InputDecoration(labelText: l10n.tr('brand')),
            ),
            const SizedBox(height: 12),
            if (!_useCustomUnit)
              DropdownButtonFormField<String>(
                key: ValueKey('prod_unit_$_selectedUnit'),
                initialValue: _units.contains(_selectedUnit)
                    ? _selectedUnit
                    : null,
                isExpanded: true,
                decoration: InputDecoration(labelText: '${l10n.tr('unit')} *'),
                items: _units
                    .map(
                      (u) => DropdownMenuItem(
                        value: u,
                        child: Text(
                          l10n.unitLabel(u),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _selectedUnit = v);
                },
              )
            else
              TextFormField(
                controller: _customUnitCtrl,
                decoration: InputDecoration(
                  labelText: '${l10n.tr('custom_unit')} *',
                ),
                validator: (v) =>
                    (_useCustomUnit && (v == null || v.trim().isEmpty))
                    ? l10n.tr('err_required')
                    : null,
              ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () =>
                    setState(() => _useCustomUnit = !_useCustomUnit),
                child: Text(
                  _useCustomUnit ? l10n.tr('unit') : l10n.tr('custom_unit'),
                ),
              ),
            ),
            TextFormField(
              controller: _minStockCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: l10n.tr('min_stock')),
              validator: (v) {
                final numVal = double.tryParse(
                  CurrencyFormatter.toEnglishDigits((v ?? '').trim()),
                );
                if (numVal == null || numVal < 0) {
                  return l10n.tr('err_non_negative');
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: InputDecoration(labelText: l10n.tr('description')),
            ),
            const SizedBox(height: 20),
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

class _AddCustomCategoryDialog extends StatefulWidget {
  const _AddCustomCategoryDialog();

  @override
  State<_AddCustomCategoryDialog> createState() =>
      _AddCustomCategoryDialogState();
}

class _AddCustomCategoryDialogState extends State<_AddCustomCategoryDialog> {
  final _enCtrl = TextEditingController();
  final _bnCtrl = TextEditingController();

  @override
  void dispose() {
    _enCtrl.dispose();
    _bnCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.tr('add_custom_category')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _enCtrl,
            decoration: InputDecoration(
              labelText: '${l10n.tr('name')} (English) *',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _bnCtrl,
            decoration: InputDecoration(
              labelText: '${l10n.tr('name')} (বাংলা)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.tr('cancel')),
        ),
        ElevatedButton(
          onPressed: () async {
            if (_enCtrl.text.trim().isEmpty) return;
            final cat = await context
                .read<AppProvider>()
                .productService
                .createCategory(
                  nameEn: _enCtrl.text.trim(),
                  nameBn: _bnCtrl.text.trim(),
                );
            if (context.mounted) Navigator.pop(context, cat);
          },
          child: Text(l10n.tr('save')),
        ),
      ],
    );
  }
}
