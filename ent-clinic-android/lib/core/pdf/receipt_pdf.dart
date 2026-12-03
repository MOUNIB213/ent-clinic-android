import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/utils/format_utils.dart';
import '../../features/payments/payments_helpers.dart';
import '../../models/payment.dart';

/// Builds the payment receipt as a PDF (A5, Arabic RTL, Amiri font).
///
/// [receiptNumber] is the short receipt number (payment id, truncated).
/// Patient/service names are passed in already resolved — the PDF layer
/// never talks to Firestore.
Future<Uint8List> buildReceiptPdf({
  required Payment payment,
  required String receiptNumber,
  String clinicName = 'عيادة الأنف والأذن والحنجرة',
  String doctorName = '',
  String clinicPhone = '',
  String clinicAddress = '',
  String currency = 'د.ج',
  String patientName = '',
  String serviceName = '',
}) async {
  final regular =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Amiri-Regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/Amiri-Bold.ttf'));
  final theme = pw.ThemeData.withFont(base: regular, bold: bold);

  final doc = pw.Document(theme: theme);
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(28),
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
              if (doctorName.isNotEmpty)
                pw.Text(
                  doctorName,
                  style: const pw.TextStyle(fontSize: 13),
                  textAlign: pw.TextAlign.center,
                ),
              if (clinicPhone.isNotEmpty || clinicAddress.isNotEmpty)
                pw.Text(
                  [clinicAddress, clinicPhone]
                      .where((s) => s.isNotEmpty)
                      .join(' — '),
                  style: const pw.TextStyle(fontSize: 11),
                  textAlign: pw.TextAlign.center,
                ),
              pw.SizedBox(height: 12),
              pw.Divider(thickness: 2),
              pw.SizedBox(height: 8),
              pw.Text(
                'إيصال دفع',
                style: pw.TextStyle(font: bold, fontSize: 17),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 12),
              _row('رقم الإيصال', receiptNumber, bold),
              _row('التاريخ', payment.date, bold),
              if (patientName.isNotEmpty)
                _row('المريض', patientName, bold),
              if (serviceName.isNotEmpty)
                _row('الخدمة', serviceName, bold),
              _row('طريقة الدفع', paymentMethodLabel(payment.method), bold),
              if (payment.note.isNotEmpty) _row('ملاحظة', payment.note, bold),
              pw.SizedBox(height: 16),
              pw.Divider(),
              pw.SizedBox(height: 8),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'المبلغ',
                    style: pw.TextStyle(font: bold, fontSize: 16),
                  ),
                  pw.Text(
                    formatCurrency(payment.amount, currency: currency),
                    style: pw.TextStyle(font: bold, fontSize: 18),
                  ),
                ],
              ),
              pw.SizedBox(height: 24),
              pw.Text(
                'شكراً لثقتكم',
                style: const pw.TextStyle(fontSize: 12),
                textAlign: pw.TextAlign.center,
              ),
            ],
          ),
        );
      },
    ),
  );
  return doc.save();
}

pw.Widget _row(String label, String value, pw.Font bold) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 4),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: pw.TextStyle(font: bold, fontSize: 13)),
        pw.Expanded(
          child: pw.Text(
            value,
            style: const pw.TextStyle(fontSize: 13),
            textAlign: pw.TextAlign.left,
          ),
        ),
      ],
    ),
  );
}
