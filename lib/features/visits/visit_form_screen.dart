import 'package:flutter/material.dart';

import '../../core/errors/firebase_unavailable_exception.dart';
import '../../core/pdf/prescription_pdf.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/error_ui.dart';
import '../../models/appointment.dart';
import '../../models/patient.dart';
import '../../models/visit.dart';
import '../../repositories/appointments_repository.dart';
import '../../repositories/patients_repository.dart';
import '../../repositories/visits_repository.dart';

/// New / edit consultation form.
///
/// Picks a patient (searchable), a date (default today), an area, and the
/// clinical fields. Optionally links the visit to one of the patient's
/// non-done appointments on the visit date — when linked, that appointment
/// is marked done on save.
class VisitFormScreen extends StatefulWidget {
  const VisitFormScreen({
    super.key,
    this.visit,
    this.initialPatientId,
    VisitsRepository? visitsRepository,
    PatientsRepository? patientsRepository,
    AppointmentsRepository? appointmentsRepository,
  })  : _visitsRepository = visitsRepository ?? const FirestoreVisitsRepository(),
        _patientsRepository =
            patientsRepository ?? const FirestorePatientsRepository(),
        _appointmentsRepository =
            appointmentsRepository ?? const FirestoreAppointmentsRepository();

  /// When non-null the form edits this visit; otherwise it creates one.
  final Visit? visit;

  /// Pre-selects this patient (e.g. when opened from a patient file).
  final String? initialPatientId;

  final VisitsRepository _visitsRepository;
  final PatientsRepository _patientsRepository;
  final AppointmentsRepository _appointmentsRepository;

  @override
  State<VisitFormScreen> createState() => _VisitFormScreenState();
}

class _VisitFormScreenState extends State<VisitFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _complaintController = TextEditingController();
  final _diagnosisController = TextEditingController();
  final _treatmentController = TextEditingController();
  final _prescriptionController = TextEditingController();
  final _notesController = TextEditingController();

  List<Patient> _patients = [];
  Patient? _selectedPatient;
  String _date = todayString();
  String _area = 'general';
  List<Appointment> _patientAppointments = [];
  String? _selectedAppointmentId;

  bool _loading = true;
  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.visit != null;

  @override
  void initState() {
    super.initState();
    final visit = widget.visit;
    if (visit != null) {
      _date = visit.date;
      _area = visit.area;
      _complaintController.text = visit.complaint;
      _diagnosisController.text = visit.diagnosis;
      _treatmentController.text = visit.treatment;
      _prescriptionController.text = visit.prescription;
      _notesController.text = visit.notes;
      _selectedAppointmentId = visit.appointmentId;
    }
    _loadPatients();
  }

  @override
  void dispose() {
    _complaintController.dispose();
    _diagnosisController.dispose();
    _treatmentController.dispose();
    _prescriptionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadPatients() async {
    try {
      final patients = await widget._patientsRepository.getAll();
      if (!mounted) return;
      Patient? selected;
      final preselectId = widget.initialPatientId ?? widget.visit?.patientId;
      if (preselectId != null) {
        for (final p in patients) {
          if (p.id == preselectId) selected = p;
        }
      }
      // Load the pre-selected patient's appointments BEFORE showing the
      // form, so the appointment dropdown never renders with a selected
      // value that is not (yet) among its items.
      if (selected != null) {
        _selectedPatient = selected;
        await _loadAppointmentsFor(selected.id);
        if (!mounted) return;
      }
      setState(() {
        _patients = patients;
        _selectedPatient = selected;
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
        _error = 'تعذّر تحميل المرضى: $e';
        _loading = false;
      });
    }
  }

  Future<void> _loadAppointmentsFor(String patientId) async {
    try {
      final appointments =
          await widget._appointmentsRepository.getByPatient(patientId);
      if (!mounted) return;
      setState(() {
        // Non-done appointments on the visit date (the linked one is kept
        // visible when editing so it is not lost).
        _patientAppointments = appointments.where((a) {
          if (a.date != _date) return false;
          if (a.id == _selectedAppointmentId) return true;
          return a.status == 'booked' ||
              a.status == 'arrived' ||
              a.status == 'in_consult';
        }).toList();
        if (_selectedAppointmentId != null &&
            !_patientAppointments.any((a) => a.id == _selectedAppointmentId)) {
          _selectedAppointmentId = null;
        }
      });
    } on FirebaseUnavailableException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذّر تحميل مواعيد المريض: $e')),
      );
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: parseDate(_date) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _date = formatDate(picked));
    if (_selectedPatient != null) {
      await _loadAppointmentsFor(_selectedPatient!.id);
    }
  }

  Future<void> _pickPatient() async {
    final picked = await showDialog<Patient>(
      context: context,
      builder: (context) => _PatientPickerDialog(patients: _patients),
    );
    if (picked == null) return;
    setState(() {
      _selectedPatient = picked;
      _selectedAppointmentId = null;
    });
    await _loadAppointmentsFor(picked.id);
  }

  Future<void> _save() async {
    if (_selectedPatient == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختر المريض أولاً.')),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final visit = Visit(
        id: widget.visit?.id ?? '',
        patientId: _selectedPatient!.id,
        date: _date,
        area: _area,
        complaint: _complaintController.text.trim(),
        diagnosis: _diagnosisController.text.trim(),
        treatment: _treatmentController.text.trim(),
        prescription: _prescriptionController.text.trim(),
        notes: _notesController.text.trim(),
        appointmentId: _selectedAppointmentId,
      );
      if (_isEditing) {
        await widget._visitsRepository.update(visit);
      } else {
        await widget._visitsRepository.add(visit);
      }
      // A linked appointment is finished once the consultation is saved.
      if (_selectedAppointmentId != null) {
        await widget._appointmentsRepository
            .setStatus(_selectedAppointmentId!, 'done');
      }
      if (!mounted) return;
      await showSuccessCheck(
        context,
        _isEditing ? 'تم حفظ تعديلات الاستشارة' : 'تم تسجيل الاستشارة بنجاح',
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on FirebaseUnavailableException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذّر حفظ الاستشارة: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'تعديل الاستشارة' : 'استشارة جديدة'),
      ),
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
                            _loadPatients();
                          },
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                )
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      // ---- Patient ----
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('المريض'),
                        subtitle: Text(
                          _selectedPatient == null
                              ? 'لم يتم اختيار مريض'
                              : '${_selectedPatient!.fullName} — ملف رقم ${_selectedPatient!.fileNumber}',
                        ),
                        trailing: OutlinedButton(
                          onPressed: _pickPatient,
                          child: const Text('اختيار'),
                        ),
                      ),
                      if (_selectedPatient != null &&
                          _selectedPatient!.allergies.trim().isNotEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.errorContainer,
                            border: Border.all(color: Theme.of(context).colorScheme.error),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'تنبيه — حساسية: ${_selectedPatient!.allergies}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      // ---- Date ----
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('التاريخ'),
                        subtitle: Text(_date),
                        trailing: OutlinedButton.icon(
                          onPressed: _pickDate,
                          icon: const Icon(Icons.calendar_today_rounded),
                          label: const Text('تغيير'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // ---- Area ----
                      DropdownButtonFormField<String>(
                        initialValue: _area,
                        decoration: const InputDecoration(
                          labelText: 'المنطقة',
                        ),
                        items: visitAreaLabels.entries
                            .map(
                              (e) => DropdownMenuItem<String>(
                                value: e.key,
                                child: Text(e.value),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _area = value);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      // ---- Appointment link ----
                      if (_selectedPatient != null)
                        DropdownButtonFormField<String?>(
                          // Keyed by patient + date: when either changes the
                          // linked appointment resets, so the field must be
                          // rebuilt from its new initial value.
                          key: ValueKey(
                            'appointment-${_selectedPatient?.id}-$_date',
                          ),
                          initialValue: _selectedAppointmentId,
                          decoration: const InputDecoration(
                            labelText: 'ربط بموعد (اختياري)',
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('بدون ربط بموعد'),
                            ),
                            ..._patientAppointments.map(
                              (a) => DropdownMenuItem<String?>(
                                value: a.id,
                                child: Text(
                                  '${a.time} — ${a.reason.isEmpty ? 'موعد' : a.reason}',
                                ),
                              ),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() => _selectedAppointmentId = value);
                          },
                        ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _complaintController,
                        decoration: const InputDecoration(
                          labelText: 'الشكوى',
                        ),
                        maxLines: 3,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _diagnosisController,
                        decoration: const InputDecoration(
                          labelText: 'التشخيص',
                        ),
                        maxLines: 3,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _treatmentController,
                        decoration: const InputDecoration(
                          labelText: 'العلاج',
                        ),
                        maxLines: 3,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _prescriptionController,
                        decoration: const InputDecoration(
                          labelText: 'الوصفة (دواء في كل سطر)',
                          hintText: 'مثال:\nأموكسيسيلين 500 ملغ — حبة 3 مرات يومياً\nباراسيتامول 1غ — عند الحاجة',
                        ),
                        maxLines: 6,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _notesController,
                        decoration: const InputDecoration(
                          labelText: 'ملاحظات',
                        ),
                        maxLines: 3,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.save_rounded),
                        label: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ الاستشارة'),
                      ),
                    ],
                  ),
                ),
    );
  }
}

/// Searchable patient picker dialog.
class _PatientPickerDialog extends StatefulWidget {
  const _PatientPickerDialog({required this.patients});

  final List<Patient> patients;

  @override
  State<_PatientPickerDialog> createState() => _PatientPickerDialogState();
}

class _PatientPickerDialogState extends State<_PatientPickerDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.patients.where((p) {
      if (_query.trim().isEmpty) return true;
      return p.fullName.toLowerCase().contains(_query.trim().toLowerCase()) ||
          '${p.fileNumber}'.contains(_query.trim());
    }).toList();
    return AlertDialog(
      title: const Text('اختيار المريض'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: const InputDecoration(
                labelText: 'بحث بالاسم أو رقم الملف',
                prefixIcon: Icon(Icons.search_rounded),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: filtered.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('لا يوجد مرضى مطابقون.'),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final patient = filtered[index];
                        return ListTile(
                          title: Text(patient.fullName),
                          subtitle:
                              Text('ملف رقم ${patient.fileNumber}'),
                          onTap: () => Navigator.of(context).pop(patient),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
      ],
    );
  }
}
