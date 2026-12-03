import 'package:flutter/material.dart';

import '../../core/utils/error_ui.dart';
import '../../models/patient.dart';
import '../../repositories/patients_repository.dart';

/// Cascade-delete flow shared by the patient list and the patient file.
///
/// 1. Counts the linked appointments / visits / payments.
/// 2. Shows an explicit warning dialog with those counts.
/// 3. On confirmation, deletes the patient AND all linked records
///    ([PatientsRepository.deleteCascade]).
///
/// Returns true when the patient was actually deleted.
Future<bool> confirmAndDeletePatient(
  BuildContext context, {
  required Patient patient,
  required PatientsRepository patientsRepository,
}) async {
  PatientRecordCounts counts;
  try {
    counts = await patientsRepository.countLinkedRecords(patient.id);
  } catch (e) {
    if (context.mounted) showErrorSnackBar(context, e);
    return false;
  }
  if (!context.mounted) return false;

  final lines = <String>[
    'سيتم حذف المريض «${patient.fullName}» (ملف رقم ${patient.fileNumber}) نهائياً.',
  ];
  if (counts.total > 0) {
    lines.add(
      'وسيتم أيضاً حذف جميع سجلاته المرتبطة: '
      '${counts.appointments} موعد، '
      '${counts.visits} استشارة، '
      '${counts.payments} دفعة.',
    );
    lines.add('هذا الإجراء لا يمكن التراجع عنه.');
  } else {
    lines.add('لا توجد سجلات مرتبطة بهذا المريض.');
  }

  final confirmed = await showConfirmDialog(
    context,
    title: 'حذف المريض',
    message: lines.join('\n\n'),
    confirmLabel: 'حذف نهائياً',
    destructive: true,
  );
  if (!confirmed || !context.mounted) return false;

  try {
    await patientsRepository.deleteCascade(patient.id);
    if (context.mounted) {
      await showSuccessCheck(context, 'تم حذف المريض وسجلاته');
    }
    return true;
  } catch (e) {
    if (context.mounted) showErrorSnackBar(context, e);
    return false;
  }
}
