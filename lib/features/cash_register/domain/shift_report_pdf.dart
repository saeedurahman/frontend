import 'dart:typed_data';

import 'package:frantend/core/utils/currency_formatter.dart';
import 'package:frantend/features/cash_register/domain/shift_report.dart';
import 'package:frantend/features/cash_register/domain/shift_text.dart';
import 'package:frantend/features/receipts/presentation/render/receipt_pdf_support.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// The closing summary on one A4 sheet, drawn on the device (works offline).
abstract final class ShiftReportPdf {
  static Future<Uint8List> render(ShiftReport report) async {
    final theme = await ReceiptPdfSupport.loadA4Fonts();
    final pdf = pw.Document();
    final difference = report.difference;

    pw.Widget text(String value, {double size = 10, bool bold = false}) =>
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: size,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
          textDirection: ReceiptPdfSupport.hasRtl(value)
              ? pw.TextDirection.rtl
              : pw.TextDirection.ltr,
        );

    pw.Widget row(String label, String value, {bool strong = false}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(child: text(label, bold: strong)),
              pw.SizedBox(width: 12),
              text(value, bold: strong),
            ],
          ),
        );

    pw.Widget heading(String value) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 14, bottom: 4),
          padding: const pw.EdgeInsets.only(bottom: 3),
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey400)),
          ),
          child: text(value, size: 11, bold: true),
        );

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          theme: theme,
        ),
        build: (_) => [
          if ((report.shopName ?? '').trim().isNotEmpty)
            text(report.shopName!, size: 16, bold: true),
          text(report.title, size: 13),
          pw.SizedBox(height: 8),
          if (report.registerName != null)
            row('Counter', report.registerName!),
          row('Opened', report.openedLine),
          if (report.closedLine != null) row('Closed', report.closedLine!),
          heading('Sales by payment method'),
          for (final r in report.sales)
            row(r.label, r.money, strong: r.strong),
          heading('Returns, expenses and credit'),
          for (final r in report.outgoing) row(r.label, r.money),
          heading('Cash drawer'),
          for (final r in report.drawer)
            row(r.label, r.money, strong: r.strong),
          if (difference != null)
            row(
              ShiftText.difference,
              ShiftReport.differenceText(difference),
              strong: true,
            ),
          if (report.summary.cashMovements.isNotEmpty) ...[
            heading(ShiftText.movements),
            for (final m in report.summary.cashMovements)
              row(
                '${ShiftReport.when(m.time)}  ${ShiftReport.movementTitle(m)}',
                '${m.intoDrawer ? '+' : '−'} ${formatPKR(m.amount)}',
              ),
          ],
          if ((report.shift.notes ?? '').trim().isNotEmpty) ...[
            heading('Note'),
            text(report.shift.notes!),
          ],
          if (report.notSynced) ...[
            pw.SizedBox(height: 12),
            text('Not synced yet: figures may still change.', size: 9),
          ],
        ],
      ),
    );
    return pdf.save();
  }
}
