import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/errors/firebase_unavailable_exception.dart';
import '../../core/pdf/prescription_pdf.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/error_ui.dart';
import '../../core/widgets/clinic_logo.dart';
import '../../models/clinic_settings.dart';
import '../../models/patient.dart';
import '../../models/visit.dart';
import '../../repositories/settings_repository.dart';

/// Full prescription view: clinic header, patient block, allergy alert,
/// diagnosis, numbered medicines, signature/stamp area, and the
/// print / save / share / Telegram actions.
class PrescriptionSheet extends StatefulWidget {
  const PrescriptionSheet({
    super.key,
    required this.visit,
    required this.patient,
    SettingsRepository? settingsRepository,
  }) : _settingsRepository =
            settingsRepository ?? const FirestoreSettingsRepository();

  final Visit visit;
  final Patient patient;
  final SettingsRepository _settingsRepository;

  @override
  State<PrescriptionSheet> createState() => _PrescriptionSheetState();
}

class _PrescriptionSheetState extends State<PrescriptionSheet> {
  ClinicSettings? _settings;
  String? _error;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final settings = await widget._settingsRepository.get();
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _loading = false;
      });
    } on FirebaseUnavailableException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذّر تحميل إعدادات العيادة: $e';
        _loading = false;
      });
    }
  }

  ClinicSettings get _effectiveSettings =>
      _settings ?? const ClinicSettings();

  Future<Uint8List> _pdfBytes() => buildPrescriptionPdf(
        settings: _effectiveSettings,
        patient: widget.patient,
        visit: widget.visit,
      );

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _print() async {
    setState(() => _busy = true);
    try {
      final bytes = await _pdfBytes();
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    } catch (e) {
      _showMessage('تعذّرت الطباعة: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveAsFile() async {
    setState(() => _busy = true);
    try {
      final bytes = await _pdfBytes();
      final dir = await getApplicationDocumentsDirectory();
      final fileName = prescriptionFileName(
        widget.patient.fileNumber,
        widget.visit.date,
      );
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes);
      if (!mounted) return;
      await showSuccessCheck(
        context,
        'تم حفظ الوصفة بنجاح',
        actionLabel: 'فتح',
        onAction: () async {
          await SharePlus.instance.share(
            ShareParams(files: [XFile(file.path)]),
          );
        },
      );
    } catch (e) {
      _showMessage('تعذّر حفظ الملف: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final bytes = await _pdfBytes();
      final dir = await getTemporaryDirectory();
      final fileName = prescriptionFileName(
        widget.patient.fileNumber,
        widget.visit.date,
      );
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'وصفة طبية — ${widget.patient.fullName}',
        ),
      );
    } catch (e) {
      _showMessage('تعذّرت المشاركة: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Telegram share: honest deep-link flow. The prescription text is copied
  /// to the clipboard and the bot chat is opened so the doctor can paste it
  /// there. No chat id is invented and nothing is sent silently.
  Future<void> _sendViaTelegram() async {
    final username =
        _effectiveSettings.telegramBotUsername.trim().replaceFirst('@', '');
    if (username.isEmpty) {
      _showMessage(
        'لم يتم إعداد بوت تلغرام بعد. أضف اسم البوت في الإعدادات أولاً.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final text = buildPrescriptionText(
        settings: _effectiveSettings,
        patient: widget.patient,
        visit: widget.visit,
      );
      await Clipboard.setData(ClipboardData(text: text));
      final uri = Uri.parse('https://t.me/$username');
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        _showMessage('تعذّر فتح تلغرام. تأكد من تثبيت التطبيق.');
        return;
      }
      _showMessage('تم نسخ نص الوصفة — الصقه في محادثة البوت لإرسالها.');
    } catch (e) {
      _showMessage('تعذّر فتح تلغرام: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visit = widget.visit;
    final patient = widget.patient;
    final settings = _effectiveSettings;
    final medicines = splitPrescriptionLines(visit.prescription);
    final age = ageFromBirthDate(patient.birthDate);
    final hasAllergies = patient.allergies.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('وصفة طبية')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off_rounded, size: 48),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _loading = true;
                              _error = null;
                            });
                            _loadSettings();
                          },
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // ---- Clinic header ----
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            const ClinicLogo(size: 72),
                            const SizedBox(height: 8),
                            Text(
                              settings.clinicName,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            if (settings.doctorName.trim().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text('د. ${settings.doctorName}'),
                              ),
                            if (settings.phone.trim().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text('الهاتف: ${settings.phone}'),
                              ),
                            if (settings.address.trim().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text('العنوان: ${settings.address}'),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // ---- Patient block ----
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _row('المريض:', patient.fullName),
                            _row('رقم الملف:', '${patient.fileNumber}'),
                            if (age > 0) _row('العمر:', '$age سنة'),
                            _row('التاريخ:', visit.date),
                            _row('المنطقة:', visitAreaLabel(visit.area)),
                            if (hasAllergies) ...[
                              const SizedBox(height: 12),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.errorContainer,
                                  border: Border.all(color: Theme.of(context).colorScheme.error),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'تنبيه — حساسية: ${patient.allergies}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // ---- Diagnosis ----
                    if (visit.diagnosis.trim().isNotEmpty)
                      _sectionCard(
                        context,
                        title: 'التشخيص',
                        child: Text(visit.diagnosis),
                      ),
                    // ---- Medicines ----
                    _sectionCard(
                      context,
                      title: 'الأدوية',
                      child: medicines.isEmpty
                          ? const Text('لا توجد أدوية موصوفة.')
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: medicines.asMap().entries.map(
                                (entry) => Padding(
                                  padding:
                                      const EdgeInsets.only(bottom: 6),
                                  child: Text(
                                    '${entry.key + 1}. ${entry.value}',
                                  ),
                                ),
                              ).toList(),
                            ),
                    ),
                    // ---- Treatment ----
                    if (visit.treatment.trim().isNotEmpty)
                      _sectionCard(
                        context,
                        title: 'العلاج',
                        child: Text(visit.treatment),
                      ),
                    // ---- Signature / stamp ----
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'الطبيب:',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (settings.doctorName.trim().isNotEmpty)
                                  Text(settings.doctorName),
                              ],
                            ),
                            Container(
                              width: 140,
                              height: 64,
                              decoration: BoxDecoration(
                                border: Border.all(color: Theme.of(context).colorScheme.outline),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              alignment: Alignment.center,
                              child: const Text(
                                'الختم والتوقيع',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // ---- Actions ----
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _busy ? null : _print,
                          icon: const Icon(Icons.print_rounded),
                          label: const Text('طباعة'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _saveAsFile,
                          icon: const Icon(Icons.save_alt_rounded),
                          label: const Text('حفظ كملف PDF'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _share,
                          icon: const Icon(Icons.share_rounded),
                          label: const Text('مشاركة'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _sendViaTelegram,
                          icon: const Icon(Icons.send_rounded),
                          label: const Text('إرسال عبر تلغرام'),
                        ),
                      ],
                    ),
                    if (_busy)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: LinearProgressIndicator(),
                      ),
                  ],
                ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(width: 6),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Widget _sectionCard(
    BuildContext context, {
    required String title,
    required Widget child,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}
