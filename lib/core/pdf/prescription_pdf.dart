import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/utils/date_utils.dart';
import '../../models/clinic_settings.dart';
import '../../models/patient.dart';
import '../../models/visit.dart';

/// Arabic area labels, shared by the PDF and the UI.
const Map<String, String> visitAreaLabels = {
  'ear': 'الأذن',
  'nose': 'الأنف',
  'throat': 'الحنجرة',
  'general': 'عام',
};

String visitAreaLabel(String area) => visitAreaLabels[area] ?? 'عام';

/// Splits the multi-line prescription text into one non-empty trimmed line
/// per medicine. Empty lines are dropped.
List<String> splitPrescriptionLines(String prescription) {
  return prescription
      .split(RegExp(r'\r\n|\r|\n'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();
}

/// File name for a saved prescription PDF, e.g. `وصفة-12-2026-12-02.pdf`.
String prescriptionFileName(int fileNumber, String date) =>
    'وصفة-$fileNumber-$date.pdf';

/// Plain-text version of the prescription.
///
/// Used for the Telegram share: the text is copied to the clipboard and the
/// bot chat is opened so the doctor can paste it there. No chat id is
/// invented — the doctor sends it from the chat themself.
String buildPrescriptionText({
  required ClinicSettings settings,
  required Patient patient,
  required Visit visit,
}) {
  final buffer = StringBuffer();
  buffer.writeln('وصفة طبية — ${settings.clinicName}');
  if (settings.doctorName.trim().isNotEmpty) {
    buffer.writeln('الطبيب: ${settings.doctorName}');
  }
  buffer.writeln('المريض: ${patient.fullName}');
  buffer.writeln('رقم الملف: ${patient.fileNumber}');
  final age = ageFromBirthDate(patient.birthDate);
  if (age > 0) buffer.writeln('العمر: $age سنة');
  buffer.writeln('التاريخ: ${visit.date}');
  buffer.writeln('المنطقة: ${visitAreaLabel(visit.area)}');
  if (patient.allergies.trim().isNotEmpty) {
    buffer.writeln('تنبيه — حساسية: ${patient.allergies}');
  }
  if (visit.diagnosis.trim().isNotEmpty) {
    buffer.writeln('التشخيص: ${visit.diagnosis}');
  }
  final medicines = splitPrescriptionLines(visit.prescription);
  if (medicines.isNotEmpty) {
    buffer.writeln('الأدوية:');
    for (var i = 0; i < medicines.length; i++) {
      buffer.writeln('${i + 1}. ${medicines[i]}');
    }
  }
  if (visit.treatment.trim().isNotEmpty) {
    buffer.writeln('العلاج: ${visit.treatment}');
  }
  if (settings.phone.trim().isNotEmpty) {
    buffer.writeln('هاتف العيادة: ${settings.phone}');
  }
  return buffer.toString().trimRight();
}

/// Builds the prescription as an A4 PDF (bytes).
///
/// Arabic text is rendered with the bundled Amiri font (regular + bold)
/// loaded from `assets/fonts/` — system fonts would render disconnected
/// Arabic letters. The document is RTL throughout.
Future<Uint8List> buildPrescriptionPdf({
  required ClinicSettings settings,
  required Patient patient,
  required Visit visit,
}) async {
  final regularData = await rootBundle.load('assets/fonts/Amiri-Regular.ttf');
  final boldData = await rootBundle.load('assets/fonts/Amiri-Bold.ttf');
  return buildPrescriptionPdfBytes(
    settings: settings,
    patient: patient,
    visit: visit,
    regularFont: pw.Font.ttf(regularData),
    boldFont: pw.Font.ttf(boldData),
  );
}

/// Pure (font-injected) PDF builder, so the layout can be unit-tested
/// without touching the asset bundle.
Future<Uint8List> buildPrescriptionPdfBytes({
  required ClinicSettings settings,
  required Patient patient,
  required Visit visit,
  required pw.Font regularFont,
  required pw.Font boldFont,
}) {
  final medicines = splitPrescriptionLines(visit.prescription);
  final age = ageFromBirthDate(patient.birthDate);
  final hasAllergies = patient.allergies.trim().isNotEmpty;

  final doc = pw.Document();
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
      build: (pw.Context context) {
        return pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // ---- Clinic header ----
              pw.Text(
                settings.clinicName,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(font: boldFont, fontSize: 20),
              ),
              if (settings.doctorName.trim().isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4),
                  child: pw.Text(
                    'د. ${settings.doctorName}',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(font: boldFont, fontSize: 14),
                  ),
                ),
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 4),
                child: pw.Text(
                  [
                    if (settings.phone.trim().isNotEmpty)
                      'الهاتف: ${settings.phone}',
                    if (settings.address.trim().isNotEmpty)
                      'العنوان: ${settings.address}',
                  ].join('  |  '),
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 11),
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Divider(thickness: 2, color: PdfColors.blue800),
              pw.SizedBox(height: 12),
              pw.Text(
                'وصفة طبية',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(font: boldFont, fontSize: 18),
              ),
              pw.SizedBox(height: 12),

              // ---- Patient block ----
              _infoRow('المريض:', patient.fullName, boldFont),
              _infoRow('رقم الملف:', '${patient.fileNumber}', boldFont),
              if (age > 0) _infoRow('العمر:', '$age سنة', boldFont),
              _infoRow('التاريخ:', visit.date, boldFont),
              _infoRow('المنطقة:', visitAreaLabel(visit.area), boldFont),
              pw.SizedBox(height: 10),

              // ---- Allergy alert ----
              if (hasAllergies)
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.red50,
                    border: pw.Border.all(color: PdfColors.red800),
                    borderRadius: const pw.BorderRadius.all(
                      pw.Radius.circular(6),
                    ),
                  ),
                  child: pw.Text(
                    'تنبيه — حساسية: ${patient.allergies}',
                    style: pw.TextStyle(font: boldFont, fontSize: 13),
                  ),
                ),
              if (hasAllergies) pw.SizedBox(height: 10),

              // ---- Diagnosis ----
              if (visit.diagnosis.trim().isNotEmpty) ...[
                _sectionTitle('التشخيص', boldFont),
                pw.Text(visit.diagnosis, style: const pw.TextStyle(fontSize: 13)),
                pw.SizedBox(height: 10),
              ],

              // ---- Medicines ----
              _sectionTitle('الأدوية', boldFont),
              if (medicines.isEmpty)
                pw.Text(
                  'لا توجد أدوية موصوفة.',
                  style: const pw.TextStyle(fontSize: 13),
                )
              else
                ...medicines.asMap().entries.map(
                      (entry) => pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 6),
                        child: pw.Text(
                          '${entry.key + 1}. ${entry.value}',
                          style: const pw.TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
              pw.SizedBox(height: 10),

              // ---- Treatment ----
              if (visit.treatment.trim().isNotEmpty) ...[
                _sectionTitle('العلاج', boldFont),
                pw.Text(visit.treatment, style: const pw.TextStyle(fontSize: 13)),
                pw.SizedBox(height: 10),
              ],

              pw.Spacer(),

              // ---- Signature / stamp area ----
              pw.Divider(color: PdfColors.grey400),
              pw.SizedBox(height: 8),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'الطبيب:',
                        style: pw.TextStyle(font: boldFont, fontSize: 13),
                      ),
                      if (settings.doctorName.trim().isNotEmpty)
                        pw.Text(
                          settings.doctorName,
                          style: const pw.TextStyle(fontSize: 13),
                        ),
                    ],
                  ),
                  pw.Container(
                    width: 160,
                    height: 70,
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey600),
                      borderRadius: const pw.BorderRadius.all(
                        pw.Radius.circular(6),
                      ),
                    ),
                    alignment: pw.Alignment.center,
                    child: pw.Text(
                      'الختم والتوقيع',
                      style: pw.TextStyle(font: boldFont, fontSize: 12),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 16),
              pw.Text(
                settings.phone.trim().isNotEmpty
                    ? 'هاتف العيادة: ${settings.phone}'
                    : settings.clinicName,
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
              ),
            ],
          ),
        );
      },
    ),
  );
  return doc.save();
}

pw.Widget _sectionTitle(String title, pw.Font boldFont) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 4),
    child: pw.Text(
      title,
      style: pw.TextStyle(font: boldFont, fontSize: 15),
    ),
  );
}

pw.Widget _infoRow(String label, String value, pw.Font boldFont) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 4),
    child: pw.Row(
      children: [
        pw.Text(label, style: pw.TextStyle(font: boldFont, fontSize: 13)),
        pw.SizedBox(width: 6),
        pw.Expanded(
          child: pw.Text(value, style: const pw.TextStyle(fontSize: 13)),
        ),
      ],
    ),
  );
}
