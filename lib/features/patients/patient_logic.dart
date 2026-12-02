import '../../models/patient.dart';

/// Next free file number: (max existing fileNumber + 1), starting at 1
/// when there are no patients yet.
int nextFileNumber(Iterable<Patient> patients) {
  var max = 0;
  for (final patient in patients) {
    if (patient.fileNumber > max) max = patient.fileNumber;
  }
  return max + 1;
}

/// Filters patients by name or phone (case-insensitive substring match).
/// An empty query returns the list unchanged (already sorted by fileNumber
/// by the repository).
List<Patient> filterPatients(List<Patient> patients, String query) {
  final q = query.trim();
  if (q.isEmpty) return List.of(patients);
  final lower = q.toLowerCase();
  return patients
      .where(
        (p) =>
            p.fullName.toLowerCase().contains(lower) ||
            p.phone.contains(q),
      )
      .toList();
}

/// Blood types offered by the patient form.
const List<String> bloodTypes = [
  'A+',
  'A-',
  'B+',
  'B-',
  'AB+',
  'AB-',
  'O+',
  'O-',
];

/// Arabic label for a gender value ('male' / 'female').
String genderLabel(String gender) => gender == 'female' ? 'أنثى' : 'ذكر';
