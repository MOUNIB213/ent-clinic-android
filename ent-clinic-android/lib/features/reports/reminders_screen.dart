import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/errors/firebase_unavailable_exception.dart';
import '../../core/utils/format_utils.dart';
import '../../models/appointment.dart';
import '../../models/patient.dart';
import '../../repositories/repositories.dart';
import 'reminders.dart';

/// Tomorrow's appointments with a ready WhatsApp reminder per row.
///
/// The reminder opens WhatsApp with a pre-filled Arabic message; nothing
/// is sent automatically. Patients without a phone number show
/// «بدون هاتف» and a disabled button.
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  final _appointments = FirestoreAppointmentsRepository();
  final _patients = FirestorePatientsRepository();
  final _settings = FirestoreSettingsRepository();

  List<Appointment> _rows = [];
  Map<String, Patient> _patientsById = {};
  String _clinicName = 'عيادة الأنف والأذن والحنجرة';
  bool _loading = true;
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
      final all = await _appointments.getByDate(tomorrowDateString());
      final patients = await _patients.getAll();
      final settings = await _settings.get();
      setState(() {
        _rows = tomorrowAppointments(all);
        _patientsById = {for (final p in patients) p.id: p};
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
        _error = 'تعذّر تحميل مواعيد الغد: $e';
        _loading = false;
      });
    }
  }

  Future<void> _sendReminder(Appointment appointment, Patient patient) async {
    final url = reminderWhatsAppUrl(
      phone: patient.phone,
      clinicName: _clinicName,
      time: appointment.time,
    );
    if (url.isEmpty) return;
    final uri = Uri.parse(url);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر فتح واتساب على هذا الجهاز.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tomorrow = tomorrowDateString();
    return Scaffold(
      appBar: AppBar(title: const Text('تذكير مواعيد الغد')),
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
              : _rows.isEmpty
                  ? Center(
                      child: Text(
                        'لا توجد مواعيد غداً ($tomorrow).',
                        textAlign: TextAlign.center,
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _rows.length,
                      itemBuilder: (context, index) {
                        final appointment = _rows[index];
                        final patient = _patientsById[appointment.patientId];
                        final name =
                            patient?.fullName ?? 'مريض غير معروف';
                        final phone = patient?.phone ?? '';
                        final hasPhone =
                            phoneToInternational(phone).isNotEmpty;
                        return Card(
                          child: ListTile(
                            title: Text(name),
                            subtitle: Text(
                              [
                                appointment.time,
                                if (appointment.reason.isNotEmpty)
                                  appointment.reason,
                                hasPhone ? phone : 'بدون هاتف',
                              ].join(' • '),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.chat_rounded),
                              color: Theme.of(context).colorScheme.secondary,
                              tooltip: hasPhone
                                  ? 'تذكير عبر واتساب'
                                  : 'بدون هاتف',
                              onPressed: hasPhone && patient != null
                                  ? () => _sendReminder(appointment, patient)
                                  : null,
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}
