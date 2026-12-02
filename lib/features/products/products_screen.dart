import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/product.dart';
import '../../providers/app_provider.dart';
import 'product_detail_screen.dart';
import 'product_form_screen.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _searchCtrl = TextEditingController();
  List<Product> _products = [];
  List<CategoryModel> _categories = [];
  int? _selectedCategoryId;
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
    final cats = await provider.productService.getCategories();
    final items = await provider.productService.getProducts(
      query: _searchCtrl.text,
      categoryId: _selectedCategoryId,
    );
    if (mounted) {
      setState(() {
        _categories = cats;
        _products = items;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isBn = l10n.isBangla;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('products'))),
      body: Column(
        children: [
          SearchFilterBar(
            controller: _searchCtrl,
            hintText:
                '${l10n.tr('search')} (${l10n.tr('name')}, SKU, ${l10n.tr('barcode')})',
            onChanged: (_) => _load(),
          ),
          if (_categories.isNotEmpty)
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
                      selected: _selectedCategoryId == null,
                      onSelected: (_) {
                        setState(() => _selectedCategoryId = null);
                        _load();
                      },
                    ),
                  ),
                  ..._categories.map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(c.displayName(isBangla: isBn)),
                        selected: _selectedCategoryId == c.id,
                        onSelected: (_) {
                          setState(() => _selectedCategoryId = c.id);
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
                : _products.isEmpty
                ? EmptyStateView(
                    icon: Icons.inventory_2_outlined,
                    message: l10n.tr('no_data'),
                    actionLabel: l10n.tr('add_product'),
                    onAction: () => _openForm(context),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _products.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final p = _products[i];
                        final stockStr = CurrencyFormatter.formatQuantity(
                          p.currentStock,
                          isBangla: isBn,
                        );
                        final unitStr = l10n.unitLabel(p.unit);
                        return Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ProductDetailScreen(productId: p.id!),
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
                                          p.displayName(isBangla: isBn),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (isBn && p.nameEn.isNotEmpty)
                                          Text(
                                            p.nameEn,
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                        if (!isBn &&
                                            p.nameBn != null &&
                                            p.nameBn!.isNotEmpty)
                                          Text(
                                            p.nameBn!,
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                        Text(
                                          [
                                            p.productCode,
                                            if (p.sku != null &&
                                                p.sku!.isNotEmpty)
                                              'SKU: ${p.sku}',
                                            if (p
                                                .categoryLabel(isBangla: isBn)
                                                .isNotEmpty)
                                              p.categoryLabel(isBangla: isBn),
                                          ].join(' • '),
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
                                        '$stockStr $unitStr',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: p.isLowStock
                                              ? AppTheme.statusDanger
                                              : AppTheme.statusSuccess,
                                        ),
                                      ),
                                      if (p.isLowStock) ...[
                                        const SizedBox(height: 4),
                                        StatusBadge(
                                          text: l10n.tr('low_stock'),
                                          color: AppTheme.statusDanger,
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
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: Text(l10n.tr('add_product')),
      ),
    );
  }

  Future<void> _openForm(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProductFormScreen()),
    );
    _load();
  }
}
