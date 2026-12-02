import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/ledger_and_dashboard.dart';

class PdfService {
  PdfService._();

  static Future<
    ({pw.Font regular, pw.Font bold, pw.Font bnRegular, pw.Font bnBold})
  >
  _loadFonts() async {
    final enRegData = await rootBundle.load(
      'assets/fonts/NotoSans-Regular.ttf',
    );
    final enBoldData = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
    final bnRegData = await rootBundle.load(
      'assets/fonts/NotoSansBengali-Regular.ttf',
    );
    final bnBoldData = await rootBundle.load(
      'assets/fonts/NotoSansBengali-Bold.ttf',
    );

    return (
      regular: pw.Font.ttf(enRegData),
      bold: pw.Font.ttf(enBoldData),
      bnRegular: pw.Font.ttf(bnRegData),
      bnBold: pw.Font.ttf(bnBoldData),
    );
  }

  /// Generates a clean offline PDF report supporting both English and Bangla text.
  static Future<Uint8List> generateReportPdf({
    required AppSettings settings,
    required String reportTitle,
    required String dateRangeLabel,
    required List<String> headers,
    required List<List<String>> rows,
    String? totalSummaryLabel,
  }) async {
    final fonts = await _loadFonts();
    final pdf = pw.Document();

    final baseStyle = pw.TextStyle(
      font: settings.isBangla ? fonts.bnRegular : fonts.regular,
      fontFallback: [fonts.bnRegular, fonts.regular],
      fontSize: 9.5,
    );
    final boldStyle = pw.TextStyle(
      font: settings.isBangla ? fonts.bnBold : fonts.bold,
      fontFallback: [fonts.bnBold, fonts.bold],
      fontSize: 9.5,
      fontWeight: pw.FontWeight.bold,
    );
    final headerTitleStyle = pw.TextStyle(
      font: settings.isBangla ? fonts.bnBold : fonts.bold,
      fontFallback: [fonts.bnBold, fonts.bold],
      fontSize: 16,
      fontWeight: pw.FontWeight.bold,
      color: PdfColor.fromHex('#0F294A'),
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(settings.businessName, style: headerTitleStyle),
                      if (settings.businessAddress.trim().isNotEmpty)
                        pw.Text(settings.businessAddress, style: baseStyle),
                      if (settings.businessPhone.trim().isNotEmpty)
                        pw.Text(settings.businessPhone, style: baseStyle),
                    ],
                  ),
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      reportTitle,
                      style: boldStyle.copyWith(fontSize: 12),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(dateRangeLabel, style: baseStyle),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Divider(color: PdfColor.fromHex('#0F294A'), thickness: 1.2),
            pw.SizedBox(height: 8),
          ],
        ),
        footer: (ctx) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'StockReturn (Offline)',
              style: baseStyle.copyWith(fontSize: 8),
            ),
            pw.Text(
              'Page ${ctx.pageNumber} / ${ctx.pagesCount}',
              style: baseStyle.copyWith(fontSize: 8),
            ),
          ],
        ),
        build: (ctx) => [
          if (rows.isEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 20),
              child: pw.Text('No records found.', style: baseStyle),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: headers,
              data: rows,
              headerStyle: boldStyle.copyWith(color: PdfColors.white),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#0F294A'),
              ),
              cellStyle: baseStyle,
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              border: pw.TableBorder.all(
                color: PdfColor.fromHex('#D5D9DF'),
                width: 0.5,
              ),
              oddRowDecoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#F8F9FA'),
              ),
            ),
          if (totalSummaryLabel != null && totalSummaryLabel.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Container(
              alignment: pw.Alignment.centerRight,
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#EEF3F8'),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                totalSummaryLabel,
                style: boldStyle.copyWith(fontSize: 11),
              ),
            ),
          ],
        ],
      ),
    );

    return pdf.save();
  }
}
