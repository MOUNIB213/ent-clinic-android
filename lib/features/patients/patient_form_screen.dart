import 'package:flutter/material.dart';

import '../../core/utils/date_utils.dart';
import '../../core/utils/error_ui.dart';
import '../../models/patient.dart';
import '../../repositories/patients_repository.dart';
import 'patient_logic.dart';

/// Add / edit patient form.
///
/// When [existing] is null a new patient is created and its file number is
/// auto-assigned (max existing fileNumber + 1, starting at 1). When editing,
/// the file number is shown but never changed.
class PatientFormScreen extends StatefulWidget {
  const PatientFormScreen({super.key, this.existing, this.patientsRepository});

  final Patient? existing;
  final PatientsRepository? patientsRepository;

  @override
  State<PatientFormScreen> createState() => _PatientFormScreenState();
}

class _PatientFormScreenState extends State<PatientFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final PatientsRepository _patientsRepository =
      widget.patientsRepository ?? FirestorePatientsRepository();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _allergiesController;
  late final TextEditingController _addressController;
  late final TextEditingController _chronicController;

  String _birthDate = '';
  String _bloodType = '';
  String _gender = 'male';
  int? _nextFileNumber;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.fullName ?? '');
    _phoneController = TextEditingController(text: existing?.phone ?? '');
    _allergiesController =
        TextEditingController(text: existing?.allergies ?? '');
    _addressController = TextEditingController(text: existing?.address ?? '');
    _chronicController =
        TextEditingController(text: existing?.chronicNotes ?? '');
    _birthDate = existing?.birthDate ?? '';
    _bloodType = existing?.bloodType ?? '';
    _gender = existing?.gender ?? 'male';
    if (!_isEditing) _loadNextFileNumber();
  }

  Future<void> _loadNextFileNumber() async {
    try {
      final next = await _patientsRepository.getNextFileNumber();
      if (mounted) setState(() => _nextFileNumber = next);
    } catch (e) {
      // The number is only a preview; saving re-checks it. Surface the
      // failure honestly instead of guessing a number.
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _allergiesController.dispose();
    _addressController.dispose();
    _chronicController.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final initial = parseDate(_birthDate) ?? DateTime(1990);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      locale: const Locale('ar'),
    );
    if (picked != null) {
      setState(() => _birthDate = formatDate(picked));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final existing = widget.existing;
      if (existing != null) {
        await _patientsRepository.update(
          existing.copyWith(
            fullName: _nameController.text.trim(),
            phone: _phoneController.text.trim(),
            birthDate: _birthDate,
            bloodType: _bloodType,
            gender: _gender,
            allergies: _allergiesController.text.trim(),
            address: _addressController.text.trim(),
            chronicNotes: _chronicController.text.trim(),
          ),
        );
      } else {
        // Re-fetch at save time so two adds in a row never share a number.
        final fileNumber =
            await _patientsRepository.getNextFileNumber();
        await _patientsRepository.add(
          Patient(
            id: '',
            fileNumber: fileNumber,
            fullName: _nameController.text.trim(),
            phone: _phoneController.text.trim(),
            birthDate: _birthDate,
            bloodType: _bloodType,
            gender: _gender,
            allergies: _allergiesController.text.trim(),
            address: _addressController.text.trim(),
            chronicNotes: _chronicController.text.trim(),
          ),
        );
      }
      if (!mounted) return;
      await showSuccessCheck(
        context,
        _isEditing ? 'تم حفظ تعديلات المريض' : 'تمت إضافة المريض بنجاح',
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
    final existing = widget.existing;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'تعديل المريض' : 'إضافة مريض جديد'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_isEditing && existing != null)
              _InfoRow(label: 'رقم الملف', value: '${existing.fileNumber}')
            else if (_nextFileNumber != null)
              _InfoRow(
                label: 'رقم الملف',
                value: '$_nextFileNumber (سيتم تعيينه تلقائياً)',
              ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'الاسم الكامل *',
                prefixIcon: Icon(Icons.person_rounded),
              ),
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'الاسم الكامل مطلوب';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneController,
              decoration: const InputDecoration(
                labelText: 'رقم الهاتف',
                prefixIcon: Icon(Icons.phone_rounded),
              ),
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cake_rounded),
              title: Text(
                _birthDate.isEmpty ? 'تاريخ الميلاد' : _birthDate,
              ),
              trailing: _birthDate.isEmpty
                  ? const Icon(Icons.calendar_today_rounded)
                  : IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      tooltip: 'مسح التاريخ',
                      onPressed: () => setState(() => _birthDate = ''),
                    ),
              onTap: _pickBirthDate,
            ),
            const Divider(),
            const SizedBox(height: 4),
            DropdownButtonFormField<String>(
              initialValue: _bloodType.isEmpty ? null : _bloodType,
              decoration: const InputDecoration(
                labelText: 'زمرة الدم',
                prefixIcon: Icon(Icons.bloodtype_rounded),
              ),
              items: bloodTypes
                  .map(
                    (type) => DropdownMenuItem(value: type, child: Text(type)),
                  )
                  .toList(),
              onChanged: (value) =>
                  setState(() => _bloodType = value ?? ''),
            ),
            const SizedBox(height: 12),
            const Text('الجنس', style: TextStyle(fontWeight: FontWeight.bold)),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'male', label: Text('ذكر')),
                ButtonSegment(value: 'female', label: Text('أنثى')),
              ],
              selected: {_gender},
              onSelectionChanged: (selected) =>
                  setState(() => _gender = selected.first),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _allergiesController,
              decoration: const InputDecoration(
                labelText: 'الحساسية',
                prefixIcon: Icon(Icons.warning_amber_rounded),
                hintText: 'مثال: البنسلين، الغبار...',
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _addressController,
              decoration: const InputDecoration(
                labelText: 'العنوان',
                prefixIcon: Icon(Icons.home_rounded),
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _chronicController,
              decoration: const InputDecoration(
                labelText: 'الأمراض المزمنة / ملاحظات',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
              maxLines: 3,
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
                label: Text(_isEditing ? 'حفظ التعديلات' : 'إضافة المريض'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
