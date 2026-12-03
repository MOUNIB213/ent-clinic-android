import 'package:flutter/material.dart';

import '../../core/widgets/motion.dart';

import '../../core/utils/date_utils.dart';
import '../../core/utils/error_ui.dart';
import '../../models/patient.dart';
import '../../repositories/patients_repository.dart';
import 'patient_delete.dart';
import 'patient_detail_screen.dart';
import 'patient_form_screen.dart';
import 'patient_logic.dart';

/// Patient list: search by name or phone, sorted by file number.
///
/// Each row shows the file number, full name, phone and computed age.
/// Tapping a row opens the patient file; the trailing menu offers edit
/// and delete (cascade delete with an explicit warning — see
/// [PatientsRepository.deleteCascade]).
class PatientsScreen extends StatefulWidget {
  const PatientsScreen({super.key, this.patientsRepository});

  final PatientsRepository? patientsRepository;

  @override
  State<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends State<PatientsScreen> {
  late final PatientsRepository _patientsRepository =
      widget.patientsRepository ?? FirestorePatientsRepository();
  final _searchController = TextEditingController();
  String _query = '';
  Stream<List<Patient>>? _stream;
  Object? _streamError;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  void _subscribe() {
    setState(() => _streamError = null);
    try {
      _stream = _patientsRepository.watchAll();
    } catch (e) {
      // watchAll() throws synchronously when Firebase is unavailable.
      setState(() => _streamError = e);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openForm({Patient? patient}) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PatientFormScreen(
          existing: patient,
          patientsRepository: _patientsRepository,
        ),
      ),
    );
  }

  Future<void> _openDetail(Patient patient) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PatientDetailScreen(patient: patient)),
    );
  }

  Future<void> _confirmDelete(Patient patient) async {
    await confirmAndDeletePatient(
      context,
      patient: patient,
      patientsRepository: _patientsRepository,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'ابحث بالاسم أو رقم الهاتف...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          Expanded(child: _buildList()),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.person_add_rounded),
        label: const Text('إضافة مريض'),
      ),
    );
  }

  Widget _buildList() {
    if (_streamError != null) {
      return _ErrorView(
        message: friendlyErrorMessage(_streamError!),
        onRetry: _subscribe,
      );
    }
    final stream = _stream;
    if (stream == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return StreamBuilder<List<Patient>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ErrorView(
            message: friendlyErrorMessage(snapshot.error!),
            onRetry: _subscribe,
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snapshot.data ?? const <Patient>[];
        final patients = filterPatients(all, _query);
        if (all.isEmpty) {
          return const _EmptyView(
            message: 'لا يوجد مرضى بعد.\nاضغط «إضافة مريض» لتسجيل أول مريض.',
          );
        }
        if (patients.isEmpty) {
          return const _EmptyView(message: 'لا توجد نتائج مطابقة للبحث.');
        }
        return ListView.builder(
          itemCount: patients.length,
          itemBuilder: (context, index) {
            final patient = patients[index];
            return Entrance(index: index, child: _PatientTile(
              patient: patient,
              onTap: () => _openDetail(patient),
              onEdit: () => _openForm(patient: patient),
              onDelete: () => _confirmDelete(patient),
            ));
          },
        );
      },
    );
  }
}

class _PatientTile extends StatelessWidget {
  const _PatientTile({
    required this.patient,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final Patient patient;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final age = ageFromBirthDate(patient.birthDate);
    final subtitle = [
      if (patient.phone.isNotEmpty) patient.phone,
      if (age > 0) 'العمر: $age سنة',
      genderLabel(patient.gender),
    ].join('  •  ');
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          child: Text('${patient.fileNumber}'),
        ),
        title: Text(
          patient.fullName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(subtitle),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') onEdit();
            if (value == 'delete') onDelete();
          },
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'edit', child: Text('تعديل')),
            PopupMenuItem(value: 'delete', child: Text('حذف')),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 16),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 48, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }
}
