import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/errors/firebase_unavailable_exception.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/format_utils.dart';
import '../../repositories/repositories.dart';
import 'monthly_report.dart';
import 'reminders_screen.dart';
import 'report_export.dart';

/// Monthly reports screen: revenue, new patients, visits, appointments,
/// top diagnoses and busiest days, with PDF / CSV export and a link to
/// tomorrow's reminders.
///
/// Starts empty: with no data in the month every figure is zero and the
/// lists state that plainly — nothing is faked.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final _payments = FirestorePaymentsRepository();
  final _patients = FirestorePatientsRepository();
  final _visits = FirestoreVisitsRepository();
  final _appointments = FirestoreAppointmentsRepository();
  final _settings = FirestoreSettingsRepository();

  String _month = monthKey();
  MonthlyReportData? _report;
  String _currency = 'د.ج';
  String _clinicName = 'عيادة الأنف والأذن والحنجرة';
  bool _loading = true;
  bool _exporting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bounds = monthBounds(_month);
      final payments = await _payments.getByDateRange(
        bounds.first,
        bounds.last,
      );
      final patients = await _patients.getAll();
      final visits = await _visits.getByDateRange(bounds.first, bounds.last);
      final appointments = await _appointments.getByDateRange(
        bounds.first,
        bounds.last,
      );
      final settings = await _settings.get();
      setState(() {
        _report = computeMonthlyReport(
          month: _month,
          payments: payments,
          patients: patients,
          visits: visits,
          appointments: appointments,
        );
        _currency = settings.currency;
        _clinicName = settings.clinicName;
        _loading = false;
      });
    } on FirebaseUnavailableException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'تعذّر تحميل التقرير: $e';
        _loading = false;
      });
    }
  }

  void _changeMonth(String month) {
    if (month == _month) return;
    setState(() => _month = month);
    _load();
  }

  Future<void> _pickMonth() async {
    final parts = _month.split('-');
    final initial = DateTime(
      int.tryParse(parts[0]) ?? DateTime.now().year,
      int.tryParse(parts[1]) ?? DateTime.now().month,
      1,
    );
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'اختر شهر التقرير',
    );
    if (picked != null) _changeMonth(monthKey(picked));
  }

  Future<void> _shareFile(String fileName, List<int> bytes) async {
    setState(() => _exporting = true);
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)]),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر تصدير التقرير: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportPdf() async {
    final report = _report;
    if (report == null) return;
    final bytes = await buildMonthlyReportPdf(
      report,
      clinicName: _clinicName,
      currency: _currency,
    );
    await _shareFile('تقرير-${report.month}.pdf', bytes);
  }

  Future<void> _exportCsv() async {
    final report = _report;
    if (report == null) return;
    final csv = buildMonthlyReportCsv(
      report,
      clinicName: _clinicName,
      currency: _currency,
    );
    await _shareFile('تقرير-${report.month}.csv', csv.codeUnits);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _load,
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                )
              : _buildBody(),
    );
  }

  Widget _buildBody() {
    final report = _report!;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded),
                  tooltip: 'الشهر السابق',
                  onPressed: () => _changeMonth(previousMonth(_month)),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: _pickMonth,
                    child: Text(
                      monthLabel(_month),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded),
                  tooltip: 'الشهر التالي',
                  onPressed: () => _changeMonth(nextMonth(_month)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.6,
          children: [
            _StatCard(
              label: 'إيرادات الشهر',
              value: formatCurrency(report.revenue, currency: _currency),
              icon: Icons.payments_rounded,
            ),
            _StatCard(
              label: 'مرضى جدد',
              value: '${report.newPatients}',
              icon: Icons.person_add_rounded,
            ),
            _StatCard(
              label: 'الاستشارات',
              value: '${report.visitsCount}',
              icon: Icons.medical_services_rounded,
            ),
            _StatCard(
              label: 'المواعيد',
              value: '${report.appointmentsCount}',
              icon: Icons.calendar_month_rounded,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'ملاحظة: المرضى المسجلون قبل إضافة تاريخ الإنشاء لا يُحتسبون ضمن «مرضى جدد».',
          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        _SectionTitle(title: 'أكثر التشخيصات شيوعاً'),
        if (report.topDiagnoses.isEmpty)
          const Text('لا توجد تشخيصات مسجلة هذا الشهر.')
        else
          for (final d in report.topDiagnoses)
            ListTile(
              dense: true,
              title: Text(d.diagnosis),
              trailing: Text('${d.count}'),
            ),
        const SizedBox(height: 8),
        _SectionTitle(title: 'أكثر الأيام ازدحاماً'),
        if (report.busiestDays.isEmpty)
          const Text('لا توجد مواعيد أو استشارات هذا الشهر.')
        else
          for (final d in report.busiestDays)
            ListTile(
              dense: true,
              title: Text(d.date),
              trailing: Text('${d.count} موعد/استشارة'),
            ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _exporting ? null : _exportPdf,
                icon: const Icon(Icons.picture_as_pdf_rounded),
                label: const Text('تصدير PDF'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _exporting ? null : _exportCsv,
                icon: const Icon(Icons.table_chart_rounded),
                label: const Text('تصدير CSV'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const RemindersScreen()),
            );
          },
          icon: const Icon(Icons.notifications_active_rounded),
          label: const Text('تذكير مواعيد الغد عبر واتساب'),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 6),
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            Text(label, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}
