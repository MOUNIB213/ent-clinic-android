import 'package:flutter/material.dart';

import '../../core/utils/date_utils.dart';
import '../../core/utils/error_ui.dart';
import '../../models/appointment.dart';
import '../../models/patient.dart';
import '../../models/service.dart';
import '../../repositories/appointments_repository.dart';
import '../../repositories/patients_repository.dart';
import '../../repositories/services_repository.dart';
import 'patient_picker_dialog.dart';

/// Book / edit appointment form.
///
/// The patient is picked with a searchable picker, the date with a date
/// picker and the time with a time picker; the service is optional.
class AppointmentFormScreen extends StatefulWidget {
  const AppointmentFormScreen({
    super.key,
    this.existing,
    this.appointmentsRepository,
    this.patientsRepository,
    this.servicesRepository,
  });

  final Appointment? existing;
  final AppointmentsRepository? appointmentsRepository;
  final PatientsRepository? patientsRepository;
  final ServicesRepository? servicesRepository;

  @override
  State<AppointmentFormScreen> createState() => _AppointmentFormScreenState();
}

class _AppointmentFormScreenState extends State<AppointmentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final AppointmentsRepository _appointmentsRepository =
      widget.appointmentsRepository ?? FirestoreAppointmentsRepository();
  late final PatientsRepository _patientsRepository =
      widget.patientsRepository ?? FirestorePatientsRepository();
  late final ServicesRepository _servicesRepository =
      widget.servicesRepository ?? FirestoreServicesRepository();
  late final TextEditingController _reasonController;

  Patient? _patient;
  String _date = '';
  TimeOfDay? _time;
  String? _serviceId;
  List<Service> _services = [];
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _reasonController = TextEditingController(text: existing?.reason ?? '');
    _date = existing?.date ?? todayString();
    if (existing != null) {
      final parts = existing.time.split(':');
      if (parts.length == 2) {
        _time = TimeOfDay(
          hour: int.tryParse(parts[0]) ?? 9,
          minute: int.tryParse(parts[1]) ?? 0,
        );
      }
      _serviceId = existing.serviceId;
      _loadPatient(existing.patientId);
    }
    _loadServices();
  }

  Future<void> _loadPatient(String patientId) async {
    try {
      final patient = await _patientsRepository.getById(patientId);
      if (mounted) setState(() => _patient = patient);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  Future<void> _loadServices() async {
    try {
      final services = await _servicesRepository.getAll();
      if (mounted) setState(() => _services = services);
    } catch (e) {
      // Services are optional for booking; a failure is shown honestly
      // but does not block the form.
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _pickPatient() async {
    final patient = await showPatientPicker(
      context,
      patientsRepository: _patientsRepository,
    );
    if (patient != null) setState(() => _patient = patient);
  }

  Future<void> _pickDate() async {
    final initial = parseDate(_date) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      locale: const Locale('ar'),
    );
    if (picked != null) setState(() => _date = formatDate(picked));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked != null) setState(() => _time = picked);
  }

  String get _timeString {
    final t = _time;
    if (t == null) return '';
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    if (_patient == null) {
      showErrorSnackBar(context, 'يرجى اختيار المريض أولاً');
      return;
    }
    if (_time == null) {
      showErrorSnackBar(context, 'يرجى اختيار وقت الموعد');
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final existing = widget.existing;
      if (existing != null) {
        await _appointmentsRepository.update(
          existing.copyWith(
            patientId: _patient!.id,
            date: _date,
            time: _timeString,
            reason: _reasonController.text.trim(),
            serviceId: _serviceId,
          ),
        );
      } else {
        await _appointmentsRepository.add(
          Appointment(
            id: '',
            patientId: _patient!.id,
            date: _date,
            time: _timeString,
            reason: _reasonController.text.trim(),
            serviceId: _serviceId,
            status: 'booked',
          ),
        );
      }
      if (!mounted) return;
      await showSuccessCheck(
        context,
        _isEditing ? 'تم حفظ تعديلات الموعد' : 'تم حجز الموعد بنجاح',
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'تعديل الموعد' : 'حجز موعد جديد'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_rounded),
              title: Text(
                _patient == null
                    ? 'اختيار المريض *'
                    : '${_patient!.fullName} (ملف ${_patient!.fileNumber})',
              ),
              subtitle: _patient == null
                  ? null
                  : Text(_patient!.phone),
              trailing: const Icon(Icons.search_rounded),
              onTap: _pickPatient,
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_rounded),
              title: Text('التاريخ: $_date'),
              onTap: _pickDate,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.access_time_rounded),
              title: Text(
                _time == null ? 'اختيار الوقت *' : 'الوقت: $_timeString',
              ),
              onTap: _pickTime,
            ),
            const Divider(),
            const SizedBox(height: 8),
            TextFormField(
              controller: _reasonController,
              decoration: const InputDecoration(
                labelText: 'سبب الزيارة',
                prefixIcon: Icon(Icons.note_alt_rounded),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _serviceId,
              decoration: const InputDecoration(
                labelText: 'الخدمة (اختياري)',
                prefixIcon: Icon(Icons.medical_services_rounded),
              ),
              items: [
                const DropdownMenuItem<String>(
                  value: null,
                  child: Text('بدون خدمة محددة'),
                ),
                ..._services.map(
                  (s) => DropdownMenuItem<String>(
                    value: s.id,
                    child: Text(s.name),
                  ),
                ),
              ],
              onChanged: (value) => setState(() => _serviceId = value),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_rounded),
                label: Text(_isEditing ? 'حفظ التعديلات' : 'حجز الموعد'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
