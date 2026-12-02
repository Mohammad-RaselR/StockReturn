import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/ledger_and_dashboard.dart';
import '../../providers/app_provider.dart';
import '../../services/pdf_service.dart';
import '../../services/report_service.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  ReportType _selectedType = ReportType.purchaseSummary;
  String _preset = 'this_month';
  late DateTime _startDate;
  late DateTime _endDate;
  List<Map<String, dynamic>> _rawRows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final range = DateFormatter.rangeForPreset(_preset);
    _startDate = range.start;
    _endDate = range.end;
    _loadReport(initial: true);
  }

  Future<void> _loadReport({bool initial = false}) async {
    if (!initial && mounted) setState(() => _loading = true);
    final rows = await context.read<AppProvider>().reportService.fetchReportRaw(
      _selectedType,
      startDate: DateFormatter.toIsoDate(_startDate),
      endDate: DateFormatter.toIsoDate(_endDate),
    );
    if (mounted) {
      setState(() {
        _rawRows = rows;
        _loading = false;
      });
    }
  }

  String _reportTitle(AppLocalizations l10n, ReportType type) {
    switch (type) {
      case ReportType.purchaseSummary:
        return l10n.tr('rep_purchase_summary');
      case ReportType.supplierPurchase:
        return l10n.tr('rep_supplier_purchase');
      case ReportType.productPurchase:
        return l10n.tr('rep_product_purchase');
      case ReportType.returnSummary:
        return l10n.tr('rep_return_summary');
      case ReportType.supplierReturn:
        return l10n.tr('rep_supplier_return');
      case ReportType.productReturn:
        return l10n.tr('rep_product_return');
      case ReportType.damagedProducts:
        return l10n.tr('rep_damaged_products');
      case ReportType.expiredProducts:
        return l10n.tr('rep_expired_products');
      case ReportType.pendingRefunds:
        return l10n.tr('rep_pending_refunds');
      case ReportType.receivedRefunds:
        return l10n.tr('rep_received_refunds');
      case ReportType.pendingReplacements:
        return l10n.tr('rep_pending_replacements');
      case ReportType.supplierPayables:
        return l10n.tr('rep_supplier_payables');
      case ReportType.lowStock:
        return l10n.tr('rep_low_stock');
    }
  }

  ({List<String> headers, List<List<String>> rows, String? totalLabel})
  _formatTable(AppLocalizations l10n, String datePattern) {
    final isBn = l10n.isBangla;
    String fmtDate(dynamic v) => DateFormatter.formatDisplay(
      v.toString(),
      pattern: datePattern,
      isBangla: isBn,
    );
    String fmtMoney(int p) => CurrencyFormatter.formatPoisha(p, isBangla: isBn);
    String fmtQty(num q) =>
        CurrencyFormatter.formatQuantity(q.toDouble(), isBangla: isBn);

    int totalPoisha = 0;
    double totalQty = 0;

    switch (_selectedType) {
      case ReportType.purchaseSummary:
        final rows = _rawRows.map((r) {
          final amt = r['total_amount_poisha'] as int;
          totalPoisha += amt;
          return [
            r['purchase_code'] as String,
            fmtDate(r['purchase_date']),
            r['supplier_name'] as String,
            l10n.purchaseTypeLabel(r['purchase_type'] as String),
            fmtMoney(amt),
          ];
        }).toList();
        return (
          headers: [
            'ID',
            l10n.tr('purchase_date'),
            l10n.tr('supplier'),
            l10n.tr('purchase_type'),
            l10n.tr('total_amount'),
          ],
          rows: rows,
          totalLabel: '${l10n.tr('total_amount')}: ${fmtMoney(totalPoisha)}',
        );

      case ReportType.supplierPurchase:
        final rows = _rawRows.map((r) {
          final amt = r['total_amount_poisha'] as int;
          totalPoisha += amt;
          return [
            r['supplier_name'] as String,
            CurrencyFormatter.formatNumber(
              r['purchase_count'] as int,
              isBangla: isBn,
            ),
            fmtMoney(amt),
          ];
        }).toList();
        return (
          headers: [
            l10n.tr('supplier'),
            l10n.tr('purchases'),
            l10n.tr('total_amount'),
          ],
          rows: rows,
          totalLabel: '${l10n.tr('total_amount')}: ${fmtMoney(totalPoisha)}',
        );

      case ReportType.productPurchase:
      case ReportType.productReturn:
        final rows = _rawRows.map((r) {
          final amt = r['total_amount_poisha'] as int;
          final qty = (r['total_qty'] as num).toDouble();
          totalPoisha += amt;
          totalQty += qty;
          final name =
              isBn &&
                  r['name_bn'] != null &&
                  (r['name_bn'] as String).isNotEmpty
              ? r['name_bn'] as String
              : r['name_en'] as String;
          return [
            name,
            '${fmtQty(qty)} ${l10n.unitLabel(r['unit'] as String)}',
            fmtMoney(amt),
          ];
        }).toList();
        return (
          headers: [
            l10n.tr('products'),
            l10n.tr('quantity'),
            l10n.tr('total_amount'),
          ],
          rows: rows,
          totalLabel:
              '${l10n.tr('quantity')}: ${fmtQty(totalQty)} | ${l10n.tr('total_amount')}: ${fmtMoney(totalPoisha)}',
        );

      case ReportType.returnSummary:
        final rows = _rawRows.map((r) {
          final amt = r['total_return_value_poisha'] as int;
          totalPoisha += amt;
          return [
            r['return_code'] as String,
            fmtDate(r['return_date']),
            r['supplier_name'] as String,
            l10n.returnReasonLabel(r['return_reason'] as String),
            fmtMoney(amt),
          ];
        }).toList();
        return (
          headers: [
            'ID',
            l10n.tr('return_date'),
            l10n.tr('supplier'),
            l10n.tr('return_reason'),
            l10n.tr('return_value'),
          ],
          rows: rows,
          totalLabel: '${l10n.tr('total_amount')}: ${fmtMoney(totalPoisha)}',
        );

      case ReportType.supplierReturn:
        final rows = _rawRows.map((r) {
          final amt = r['total_amount_poisha'] as int;
          totalPoisha += amt;
          return [
            r['supplier_name'] as String,
            CurrencyFormatter.formatNumber(
              r['return_count'] as int,
              isBangla: isBn,
            ),
            fmtQty(r['total_qty'] as num),
            fmtMoney(amt),
          ];
        }).toList();
        return (
          headers: [
            l10n.tr('supplier'),
            l10n.tr('returns'),
            l10n.tr('quantity'),
            l10n.tr('total_amount'),
          ],
          rows: rows,
          totalLabel: '${l10n.tr('total_amount')}: ${fmtMoney(totalPoisha)}',
        );

      case ReportType.damagedProducts:
      case ReportType.expiredProducts:
        final rows = _rawRows.map((r) {
          final amt = r['return_value_poisha'] as int;
          final qty = (r['return_qty'] as num).toDouble();
          totalPoisha += amt;
          totalQty += qty;
          final name =
              isBn &&
                  r['name_bn'] != null &&
                  (r['name_bn'] as String).isNotEmpty
              ? r['name_bn'] as String
              : r['name_en'] as String;
          return [
            fmtDate(r['return_date']),
            r['supplier_name'] as String,
            name,
            '${fmtQty(qty)} ${l10n.unitLabel(r['unit'] as String)}',
            fmtMoney(amt),
          ];
        }).toList();
        return (
          headers: [
            l10n.tr('return_date'),
            l10n.tr('supplier'),
            l10n.tr('products'),
            l10n.tr('quantity'),
            l10n.tr('return_value'),
          ],
          rows: rows,
          totalLabel: '${l10n.tr('total_amount')}: ${fmtMoney(totalPoisha)}',
        );

      case ReportType.pendingRefunds:
        final rows = _rawRows.map((r) {
          final out = r['outstanding_poisha'] as int;
          totalPoisha += out;
          return [
            r['claim_code'] as String,
            fmtDate(r['return_date']),
            r['supplier_name'] as String,
            fmtMoney(r['expected_amount_poisha'] as int),
            fmtMoney(out),
          ];
        }).toList();
        return (
          headers: [
            'ID',
            l10n.tr('return_date'),
            l10n.tr('supplier'),
            l10n.tr('expected_refund'),
            l10n.tr('outstanding_refund'),
          ],
          rows: rows,
          totalLabel:
              '${l10n.tr('outstanding_refund')}: ${fmtMoney(totalPoisha)}',
        );

      case ReportType.receivedRefunds:
        final rows = _rawRows.map((r) {
          final amt = r['amount_poisha'] as int;
          totalPoisha += amt;
          return [
            r['claim_code'] as String,
            fmtDate(r['resolution_date']),
            r['supplier_name'] as String,
            l10n.paymentMethodLabel((r['payment_method'] as String?) ?? 'cash'),
            fmtMoney(amt),
          ];
        }).toList();
        return (
          headers: [
            'ID',
            l10n.tr('refund_date'),
            l10n.tr('supplier'),
            l10n.tr('payment_method'),
            l10n.tr('received_refund'),
          ],
          rows: rows,
          totalLabel: '${l10n.tr('received_refund')}: ${fmtMoney(totalPoisha)}',
        );

      case ReportType.pendingReplacements:
        final rows = _rawRows.map((r) {
          final out = (r['outstanding_qty'] as num).toDouble();
          totalQty += out;
          return [
            r['claim_code'] as String,
            fmtDate(r['return_date']),
            r['supplier_name'] as String,
            fmtQty(r['expected_qty'] as num),
            fmtQty(out),
          ];
        }).toList();
        return (
          headers: [
            'ID',
            l10n.tr('return_date'),
            l10n.tr('supplier'),
            l10n.tr('expected_replacement'),
            l10n.tr('outstanding_replacement'),
          ],
          rows: rows,
          totalLabel:
              '${l10n.tr('outstanding_replacement')}: ${fmtQty(totalQty)}',
        );

      case ReportType.supplierPayables:
        final rows = _rawRows.map((r) {
          final pur = r['total_purchases'] as int;
          final paid = r['total_paid'] as int;
          final cred = r['total_credit_adj'] as int;
          final payable = (pur - paid - cred).clamp(0, pur);
          totalPoisha += payable;
          return [
            r['supplier_name'] as String,
            fmtMoney(pur),
            fmtMoney(paid + cred),
            fmtMoney(payable),
          ];
        }).toList();
        return (
          headers: [
            l10n.tr('supplier'),
            l10n.tr('total_purchases'),
            l10n.tr('amount_paid'),
            l10n.tr('outstanding_payable'),
          ],
          rows: rows,
          totalLabel:
              '${l10n.tr('outstanding_payable')}: ${fmtMoney(totalPoisha)}',
        );

      case ReportType.lowStock:
        final rows = _rawRows.map((r) {
          final name =
              isBn &&
                  r['name_bn'] != null &&
                  (r['name_bn'] as String).isNotEmpty
              ? r['name_bn'] as String
              : r['name_en'] as String;
          final unit = l10n.unitLabel(r['unit'] as String);
          return [
            r['product_code'] as String,
            name,
            '${fmtQty(r['current_stock'] as num)} $unit',
            '${fmtQty(r['min_stock'] as num)} $unit',
          ];
        }).toList();
        return (
          headers: [
            'Code',
            l10n.tr('products'),
            l10n.tr('current_stock'),
            l10n.tr('min_stock'),
          ],
          rows: rows,
          totalLabel: null,
        );
    }
  }

  Future<void> _exportPdf({bool share = false}) async {
    final l10n = AppLocalizations.of(context);
    final settings = context.read<AppProvider>().settings;
    final table = _formatTable(l10n, settings.dateFormat);
    final dateRangeStr =
        '${DateFormatter.formatDateTime(_startDate, pattern: settings.dateFormat, isBangla: l10n.isBangla)} - ${DateFormatter.formatDateTime(_endDate, pattern: settings.dateFormat, isBangla: l10n.isBangla)}';

    final bytes = await PdfService.generateReportPdf(
      settings: settings,
      reportTitle: _reportTitle(l10n, _selectedType),
      dateRangeLabel: dateRangeStr,
      headers: table.headers,
      rows: table.rows,
      totalSummaryLabel: table.totalLabel,
    );

    if (share) {
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'stockreturn_bd_${_selectedType.name}.pdf',
      );
    } else {
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'stockreturn_bd_${_selectedType.name}.pdf',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = context.select<AppProvider, AppSettings>(
      (p) => p.settings,
    );
    final table = _formatTable(l10n, settings.dateFormat);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tr('reports')),
        actions: [
          IconButton(
            icon: const Icon(Icons.print_outlined),
            tooltip: l10n.tr('export_pdf'),
            onPressed: () => _exportPdf(share: false),
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: l10n.tr('share_pdf'),
            onPressed: () => _exportPdf(share: true),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: DropdownButtonFormField<ReportType>(
              initialValue: _selectedType,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.tr('reports')),
              items: ReportType.values
                  .map(
                    (t) => DropdownMenuItem(
                      value: t,
                      child: Text(_reportTitle(l10n, t)),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) {
                  setState(() => _selectedType = v);
                  _loadReport();
                }
              },
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final p in [
                  'today',
                  'this_week',
                  'this_month',
                  'last_month',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(l10n.tr(p)),
                      selected: _preset == p,
                      onSelected: (_) {
                        final r = DateFormatter.rangeForPreset(p);
                        setState(() {
                          _preset = p;
                          _startDate = r.start;
                          _endDate = r.end;
                        });
                        _loadReport();
                      },
                    ),
                  ),
                ChoiceChip(
                  label: Text(l10n.tr('custom_range')),
                  selected: _preset == 'custom',
                  onSelected: (_) async {
                    final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2018),
                      lastDate: DateTime(2100),
                      initialDateRange: DateTimeRange(
                        start: _startDate,
                        end: _endDate,
                      ),
                    );
                    if (picked != null) {
                      setState(() {
                        _preset = 'custom';
                        _startDate = picked.start;
                        _endDate = picked.end;
                      });
                      _loadReport();
                    }
                  },
                ),
              ],
            ),
          ),
          if (table.totalLabel != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
              child: Card(
                color: AppTheme.primaryNavy.withValues(alpha: 0.06),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${DateFormatter.formatDateTime(_startDate, pattern: settings.dateFormat, isBangla: l10n.isBangla)} → ${DateFormatter.formatDateTime(_endDate, pattern: settings.dateFormat, isBangla: l10n.isBangla)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          table.totalLabel!,
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : table.rows.isEmpty
                ? EmptyStateView(
                    icon: Icons.bar_chart_outlined,
                    message: l10n.tr('no_data'),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    scrollDirection: Axis.vertical,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: WidgetStateProperty.all(
                          AppTheme.primaryNavy.withValues(alpha: 0.08),
                        ),
                        columns: table.headers
                            .map(
                              (h) => DataColumn(
                                label: Text(
                                  h,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        rows: table.rows
                            .map(
                              (r) => DataRow(
                                cells: r
                                    .map((cell) => DataCell(Text(cell)))
                                    .toList(),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
