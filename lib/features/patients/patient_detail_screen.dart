import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/utils/date_utils.dart';
import '../../core/utils/error_ui.dart';
import '../../models/appointment.dart';
import '../../models/patient.dart';
import '../../models/visit.dart';
import '../../repositories/appointments_repository.dart';
import '../../repositories/attachments_repository.dart';
import '../../repositories/patients_repository.dart';
import '../../repositories/visits_repository.dart';
import '../appointments/appointment_actions.dart';
import '../attachments/attachments_section.dart';
import 'patient_delete.dart';
import 'patient_form_screen.dart';
import 'patient_logic.dart';

/// Patient file (detail) screen.
///
/// Header with file number, name, phone (tap to call), age, blood type,
/// a prominent allergy alert when allergies are recorded, address and
/// chronic notes; then the patient's visits and appointments, each row
/// tappable to open the record (visit details dialog / appointment
/// actions sheet).
class PatientDetailScreen extends StatefulWidget {
  const PatientDetailScreen({
    super.key,
    required this.patient,
    this.patientsRepository,
    this.appointmentsRepository,
    this.visitsRepository,
    this.attachmentsRepository,
  });

  final Patient patient;
  final PatientsRepository? patientsRepository;
  final AppointmentsRepository? appointmentsRepository;
  final VisitsRepository? visitsRepository;
  final AttachmentsRepository? attachmentsRepository;

  @override
  State<PatientDetailScreen> createState() => _PatientDetailScreenState();
}

class _PatientDetailScreenState extends State<PatientDetailScreen> {
  late final PatientsRepository _patientsRepository =
      widget.patientsRepository ?? FirestorePatientsRepository();
  late final AppointmentsRepository _appointmentsRepository =
      widget.appointmentsRepository ?? FirestoreAppointmentsRepository();
  late final VisitsRepository _visitsRepository =
      widget.visitsRepository ?? FirestoreVisitsRepository();
  Future<void> _callPhone() async {
    final phone = widget.patient.phone.trim();
    if (phone.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone);
    if (!await launchUrl(uri)) {
      if (mounted) {
        showErrorSnackBar(context, 'تعذر فتح تطبيق الاتصال');
      }
    }
  }

  Future<void> _openEdit() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PatientFormScreen(
          existing: widget.patient,
          patientsRepository: _patientsRepository,
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final deleted = await confirmAndDeletePatient(
      context,
      patient: widget.patient,
      patientsRepository: _patientsRepository,
    );
    if (deleted && mounted) Navigator.of(context).pop();
  }

  void _showVisitDetails(Visit visit) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('استشارة — ${visit.date}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DetailRow(label: 'المنطقة', value: visitAreaLabel(visit.area)),
              if (visit.complaint.isNotEmpty)
                _DetailRow(label: 'الشكوى', value: visit.complaint),
              if (visit.diagnosis.isNotEmpty)
                _DetailRow(label: 'التشخيص', value: visit.diagnosis),
              if (visit.treatment.isNotEmpty)
                _DetailRow(label: 'العلاج', value: visit.treatment),
              if (visit.prescription.isNotEmpty)
                _DetailRow(label: 'الوصفة', value: visit.prescription),
              if (visit.notes.isNotEmpty)
                _DetailRow(label: 'ملاحظات', value: visit.notes),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final patient = widget.patient;
    final age = ageFromBirthDate(patient.birthDate);
    return Scaffold(
      appBar: AppBar(
        title: Text('ملف ${patient.fullName}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_rounded),
            tooltip: 'تعديل',
            onPressed: _openEdit,
          ),
          IconButton(
            icon: const Icon(Icons.delete_rounded),
            tooltip: 'حذف',
            onPressed: _delete,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildHeader(patient, age),
          const SizedBox(height: 20),
          _buildSectionTitle('الاستشارات'),
          _buildVisitsSection(),
          const SizedBox(height: 16),
          _buildSectionTitle('المواعيد'),
          _buildAppointmentsSection(),
          const SizedBox(height: 16),
          AttachmentsSection(
            patientId: patient.id,
            attachmentsRepository: widget.attachmentsRepository,
            visitsRepository: _visitsRepository,
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(Patient patient, int age) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  child: Text(
                    '${patient.fileNumber}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        patient.fullName,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text('رقم الملف: ${patient.fileNumber}'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (patient.phone.isNotEmpty)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.phone_rounded),
                title: Text(patient.phone, textDirection: TextDirection.ltr),
                trailing: Icon(
                  Icons.call_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                onTap: _callPhone,
              ),
            if (age > 0)
              _HeaderRow(label: 'العمر', value: '$age سنة'),
            if (patient.birthDate.isNotEmpty)
              _HeaderRow(label: 'تاريخ الميلاد', value: patient.birthDate),
            if (patient.bloodType.isNotEmpty)
              _HeaderRow(label: 'زمرة الدم', value: patient.bloodType),
            _HeaderRow(label: 'الجنس', value: genderLabel(patient.gender)),
            if (patient.address.isNotEmpty)
              _HeaderRow(label: 'العنوان', value: patient.address),
            if (patient.chronicNotes.isNotEmpty)
              _HeaderRow(
                label: 'الأمراض المزمنة',
                value: patient.chronicNotes,
              ),
            if (patient.allergies.isNotEmpty)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  border: Border.all(color: Theme.of(context).colorScheme.error),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Theme.of(context).colorScheme.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'تنبيه حساسية: ${patient.allergies}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }

  Widget _buildVisitsSection() {
    return StreamBuilder<List<Visit>>(
      stream: _visitsRepository.watchByPatient(widget.patient.id),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _SectionError(message: friendlyErrorMessage(snapshot.error!));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final visits = snapshot.data ?? const <Visit>[];
        if (visits.isEmpty) {
          return const _SectionEmpty(message: 'لا توجد استشارات مسجلة.');
        }
        return Column(
          children: visits
              .map(
                (visit) => Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    leading: const Icon(Icons.medical_services_rounded),
                    title: Text(
                      visit.diagnosis.isNotEmpty
                          ? visit.diagnosis
                          : visit.complaint.isNotEmpty
                              ? visit.complaint
                              : 'استشارة',
                    ),
                    subtitle: Text(
                      '${visit.date}  •  ${visitAreaLabel(visit.area)}',
                    ),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: () => _showVisitDetails(visit),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _buildAppointmentsSection() {
    return StreamBuilder<List<Appointment>>(
      stream:
          _appointmentsRepository.watchByPatient(widget.patient.id),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _SectionError(message: friendlyErrorMessage(snapshot.error!));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final appointments = snapshot.data ?? const <Appointment>[];
        if (appointments.isEmpty) {
          return const _SectionEmpty(message: 'لا توجد مواعيد مسجلة.');
        }
        return Column(
          children: appointments
              .map(
                (appointment) => Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Text(
                        appointment.time,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    title: Text(
                      appointment.reason.isNotEmpty
                          ? appointment.reason
                          : 'موعد',
                    ),
                    subtitle: Text(appointment.date),
                    trailing: AppointmentStatusChip(
                      status: appointment.status,
                    ),
                    onTap: () => showAppointmentActions(
                      context,
                      appointment: appointment,
                      appointmentsRepository: _appointmentsRepository,
                      patientName: widget.patient.fullName,
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

/// Arabic label for a visit area ('ear' / 'nose' / 'throat' / 'general').
String visitAreaLabel(String area) {
  switch (area) {
    case 'ear':
      return 'الأذن';
    case 'nose':
      return 'الأنف';
    case 'throat':
      return 'الحنجرة';
    default:
      return 'عام';
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value)),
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
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(value),
        ],
      ),
    );
  }
}

class _SectionEmpty extends StatelessWidget {
  const _SectionEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(message, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
    );
  }
}

class _SectionError extends StatelessWidget {
  const _SectionError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, color: Theme.of(context).colorScheme.error, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}
