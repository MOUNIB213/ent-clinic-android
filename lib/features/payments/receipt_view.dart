import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/pdf/receipt_pdf.dart';
import '../../core/utils/format_utils.dart';
import '../../core/widgets/clinic_logo.dart';
import '../../models/payment.dart';
import 'payments_helpers.dart';

/// Short receipt number: first 8 characters of the payment id.
String receiptNumberOf(Payment payment) =>
    payment.id.length > 8 ? payment.id.substring(0, 8) : payment.id;

/// Receipt view (dialog content): clinic header + logo, receipt details,
/// and print / save-as-PDF / share buttons.
///
/// The PDF is built by [buildReceiptPdf]; this widget only presents it and
/// wires the actions. All errors surface as Arabic SnackBar messages.
class ReceiptView extends StatelessWidget {
  const ReceiptView({
    super.key,
    required this.payment,
    this.clinicName = 'عيادة الأنف والأذن والحنجرة',
    this.doctorName = '',
    this.clinicPhone = '',
    this.clinicAddress = '',
    this.currency = 'د.ج',
    this.patientName = '',
    this.serviceName = '',
  });

  final Payment payment;
  final String clinicName;
  final String doctorName;
  final String clinicPhone;
  final String clinicAddress;
  final String currency;
  final String patientName;
  final String serviceName;

  String get _receiptNumber => receiptNumberOf(payment);

  String get _fileName =>
      'إيصال-${payment.date}-$_receiptNumber.pdf';

  Future<Uint8List> _pdfBytes() => buildReceiptPdf(
        payment: payment,
        receiptNumber: _receiptNumber,
        clinicName: clinicName,
        doctorName: doctorName,
        clinicPhone: clinicPhone,
        clinicAddress: clinicAddress,
        currency: currency,
        patientName: patientName,
        serviceName: serviceName,
      );

  Future<File> _savePdfFile() async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$_fileName');
    await file.writeAsBytes(await _pdfBytes());
    return file;
  }

  void _showError(BuildContext context, Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تعذّر إنشاء الإيصال: $error')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ClinicLogo(size: 56),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      clinicName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (doctorName.isNotEmpty) Text(doctorName),
                    Text('إيصال دفع', style: Theme.of(context).textTheme.titleLarge),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          _DetailRow(label: 'رقم الإيصال', value: _receiptNumber),
          _DetailRow(label: 'التاريخ', value: payment.date),
          if (patientName.isNotEmpty)
            _DetailRow(label: 'المريض', value: patientName),
          if (serviceName.isNotEmpty)
            _DetailRow(label: 'الخدمة', value: serviceName),
          _DetailRow(
            label: 'طريقة الدفع',
            value: paymentMethodLabel(payment.method),
          ),
          if (payment.note.isNotEmpty)
            _DetailRow(label: 'ملاحظة', value: payment.note),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'المبلغ',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Text(
                  formatCurrency(payment.amount, currency: currency),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              ElevatedButton.icon(
                icon: const Icon(Icons.print),
                label: const Text('طباعة'),
                onPressed: () async {
                  try {
                    await Printing.layoutPdf(
                      onLayout: (_) async => _pdfBytes(),
                    );
                  } catch (e) {
                    if (context.mounted) _showError(context, e);
                  }
                },
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.save_alt),
                label: const Text('حفظ PDF'),
                onPressed: () async {
                  try {
                    final file = await _savePdfFile();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تم حفظ الإيصال: ${file.path}')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) _showError(context, e);
                  }
                },
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.share),
                label: const Text('مشاركة'),
                onPressed: () async {
                  try {
                    final file = await _savePdfFile();
                    await SharePlus.instance.share(
                      ShareParams(files: [XFile(file.path)]),
                    );
                  } catch (e) {
                    if (context.mounted) _showError(context, e);
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(value, textAlign: TextAlign.left)),
        ],
      ),
    );
  }
}
