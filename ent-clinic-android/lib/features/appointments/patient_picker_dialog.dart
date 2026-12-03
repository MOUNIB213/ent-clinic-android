import 'package:flutter/material.dart';

import '../../core/utils/error_ui.dart';
import '../../models/patient.dart';
import '../../repositories/patients_repository.dart';
import '../patients/patient_logic.dart';

/// Searchable patient picker dialog.
///
/// Returns the chosen [Patient], or null when dismissed. Loads patients
/// from the repository (sorted by file number) and filters by name/phone
/// as the user types.
Future<Patient?> showPatientPicker(
  BuildContext context, {
  PatientsRepository? patientsRepository,
}) async {
  final repo = patientsRepository ?? FirestorePatientsRepository();
  return showDialog<Patient>(
    context: context,
    builder: (context) => _PatientPickerDialog(repository: repo),
  );
}

class _PatientPickerDialog extends StatefulWidget {
  const _PatientPickerDialog({required this.repository});

  final PatientsRepository repository;

  @override
  State<_PatientPickerDialog> createState() => _PatientPickerDialogState();
}

class _PatientPickerDialogState extends State<_PatientPickerDialog> {
  late final Future<List<Patient>> _future;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = widget.repository.getAll();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('اختيار المريض'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: const InputDecoration(
                hintText: 'ابحث بالاسم أو رقم الهاتف...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: FutureBuilder<List<Patient>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        friendlyErrorMessage(snapshot.error!),
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    );
                  }
                  final patients =
                      filterPatients(snapshot.data ?? const [], _query);
                  if (patients.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('لا يوجد مرضى مطابقون.'),
                    );
                  }
                  return ListView.builder(
                    shrinkWrap: true,
                    itemCount: patients.length,
                    itemBuilder: (context, index) {
                      final patient = patients[index];
                      return ListTile(
                        leading: CircleAvatar(
                          child: Text('${patient.fileNumber}'),
                        ),
                        title: Text(patient.fullName),
                        subtitle: Text(patient.phone),
                        onTap: () =>
                            Navigator.of(context).pop(patient),
                      );
                    },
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
