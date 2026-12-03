import 'package:flutter/material.dart';

import '../../core/errors/firebase_unavailable_exception.dart';
import '../../core/pdf/prescription_pdf.dart';
import '../../core/utils/date_utils.dart';
import '../../models/patient.dart';
import '../../models/visit.dart';
import '../../repositories/attachments_repository.dart';
import '../../repositories/visits_repository.dart';
import '../attachments/attachments_section.dart';
import 'prescription_sheet.dart';
import 'visit_form_screen.dart';

/// Detail view of one consultation: patient header (name, file number, age,
/// allergies alert) plus every visit field, with edit / delete / prescription
/// actions.
class VisitDetailScreen extends StatefulWidget {
  const VisitDetailScreen({
    super.key,
    required this.visit,
    required this.patient,
    VisitsRepository? visitsRepository,
    this.attachmentsRepository,
  }) : _visitsRepository = visitsRepository ?? const FirestoreVisitsRepository();

  final Visit visit;
  final Patient patient;
  final VisitsRepository _visitsRepository;
  final AttachmentsRepository? attachmentsRepository;

  @override
  State<VisitDetailScreen> createState() => _VisitDetailScreenState();
}

class _VisitDetailScreenState extends State<VisitDetailScreen> {
  late Visit _visit;

  @override
  void initState() {
    super.initState();
    _visit = widget.visit;
  }

  Future<void> _edit() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VisitFormScreen(visit: _visit),
      ),
    );
    if (changed == true && mounted) {
      // Reload the edited visit so the detail view shows fresh data.
      try {
        final fresh =
            await widget._visitsRepository.getById(_visit.id);
        if (fresh != null && mounted) {
          setState(() => _visit = fresh);
        }
      } on FirebaseUnavailableException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.message)),
          );
        }
      }
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الاستشارة'),
        content: const Text('هل أنت متأكد من حذف هذه الاستشارة؟ لا يمكن التراجع عن هذا الإجراء.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget._visitsRepository.delete(_visit.id);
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
        SnackBar(content: Text('تعذّر حذف الاستشارة: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final patient = widget.patient;
    final age = ageFromBirthDate(patient.birthDate);
    final hasAllergies = patient.allergies.trim().isNotEmpty;
    final medicines = splitPrescriptionLines(_visit.prescription);

    return Scaffold(
      appBar: AppBar(
        title: const Text('تفاصيل الاستشارة'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_rounded),
            tooltip: 'تعديل',
            onPressed: _edit,
          ),
          IconButton(
            icon: const Icon(Icons.delete_rounded),
            tooltip: 'حذف',
            onPressed: _confirmDelete,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ---- Patient header ----
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    patient.fullName,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text('رقم الملف: ${patient.fileNumber}'),
                  if (age > 0) Text('العمر: $age سنة'),
                  if (patient.phone.trim().isNotEmpty)
                    Text('الهاتف: ${patient.phone}'),
                  if (hasAllergies) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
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
          _fieldCard(context, 'التاريخ', _visit.date),
          _fieldCard(context, 'المنطقة', visitAreaLabel(_visit.area)),
          if (_visit.complaint.trim().isNotEmpty)
            _fieldCard(context, 'الشكوى', _visit.complaint),
          if (_visit.diagnosis.trim().isNotEmpty)
            _fieldCard(context, 'التشخيص', _visit.diagnosis),
          if (_visit.treatment.trim().isNotEmpty)
            _fieldCard(context, 'العلاج', _visit.treatment),
          if (medicines.isNotEmpty)
            _fieldCard(
              context,
              'الوصفة',
              medicines
                  .asMap()
                  .entries
                  .map((e) => '${e.key + 1}. ${e.value}')
                  .join('\n'),
            ),
          if (_visit.notes.trim().isNotEmpty)
            _fieldCard(context, 'ملاحظات', _visit.notes),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PrescriptionSheet(
                    visit: _visit,
                    patient: patient,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.receipt_long_rounded),
            label: const Text('عرض الوصفة'),
          ),
          const SizedBox(height: 20),
          AttachmentsSection(
            patientId: patient.id,
            visitId: _visit.id,
            attachmentsRepository: widget.attachmentsRepository,
          ),
        ],
      ),
    );
  }

  Widget _fieldCard(BuildContext context, String title, String value) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(value),
          ],
        ),
      ),
    );
  }
}
