import 'package:csv/csv.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/utils/format_utils.dart';
import 'monthly_report.dart';

/// Builds the monthly report as CSV text (Arabic headers).
///
/// The returned text starts with a UTF-8 BOM so Microsoft Excel opens the
/// Arabic text correctly.
String buildMonthlyReportCsv(
  MonthlyReportData data, {
  required String clinicName,
  required String currency,
}) {
  final rows = <List<dynamic>>[
    ['تقرير شهري', clinicName],
    ['الشهر', monthLabel(data.month)],
    [],
    ['البيان', 'القيمة'],
    ['إيرادات الشهر', formatCurrency(data.revenue, currency: currency)],
    ['مرضى جدد', data.newPatients],
    ['عدد الاستشارات', data.visitsCount],
    ['عدد المواعيد', data.appointmentsCount],
    [],
    ['أكثر التشخيصات شيوعاً', 'عدد المرات'],
    for (final d in data.topDiagnoses) [d.diagnosis, d.count],
    [],
    ['أكثر الأيام ازدحاماً', 'عدد المواعيد والاستشارات'],
    for (final d in data.busiestDays) [d.date, d.count],
  ];
  return '\uFEFF${const ListToCsvConverter().convert(rows)}';
}

/// Builds the monthly report as a PDF (RTL Arabic, Amiri font bundled with
/// the app — the same font family used for Arabic PDF text elsewhere).
Future<Uint8List> buildMonthlyReportPdf(
  MonthlyReportData data, {
  required String clinicName,
  required String currency,
}) async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Amiri-Regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Amiri-Bold.ttf'),
  );
  final theme = pw.ThemeData.withFont(base: regular, bold: bold);

  pw.Widget statRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(font: bold, fontSize: 13)),
          pw.Text(value, style: pw.TextStyle(font: regular, fontSize: 13)),
        ],
      ),
    );
  }

  pw.Widget sectionTitle(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 16, bottom: 6),
      child: pw.Text(
        title,
        style: pw.TextStyle(font: bold, fontSize: 15),
      ),
    );
  }

  final doc = pw.Document(theme: theme);
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (context) {
        return pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text(
                clinicName,
                style: pw.TextStyle(font: bold, fontSize: 20),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'التقرير الشهري — ${monthLabel(data.month)}',
                style: pw.TextStyle(font: bold, fontSize: 16),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 16),
              statRow(
                'إيرادات الشهر',
                formatCurrency(data.revenue, currency: currency),
              ),
              statRow('مرضى جدد', '${data.newPatients}'),
              statRow('عدد الاستشارات', '${data.visitsCount}'),
              statRow('عدد المواعيد', '${data.appointmentsCount}'),
              sectionTitle('أكثر التشخيصات شيوعاً'),
              if (data.topDiagnoses.isEmpty)
                pw.Text(
                  'لا توجد تشخيصات مسجلة هذا الشهر.',
                  style: pw.TextStyle(font: regular, fontSize: 12),
                )
              else
                for (final d in data.topDiagnoses)
                  statRow(d.diagnosis, '${d.count}'),
              sectionTitle('أكثر الأيام ازدحاماً'),
              if (data.busiestDays.isEmpty)
                pw.Text(
                  'لا توجد مواعيد أو استشارات هذا الشهر.',
                  style: pw.TextStyle(font: regular, fontSize: 12),
                )
              else
                for (final d in data.busiestDays) statRow(d.date, '${d.count}'),
            ],
          ),
        );
      },
    ),
  );
  return doc.save();
}
