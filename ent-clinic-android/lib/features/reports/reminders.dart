import '../../core/utils/date_utils.dart';
import '../../core/utils/format_utils.dart';
import '../../models/appointment.dart';

/// Tomorrow's date as `YYYY-MM-DD`.
String tomorrowDateString([DateTime? now]) {
  final ref = now ?? DateTime.now();
  final tomorrow = DateTime(ref.year, ref.month, ref.day + 1);
  return formatDate(tomorrow);
}

/// Tomorrow's appointments, excluding cancelled and no-show ones.
List<Appointment> tomorrowAppointments(
  List<Appointment> appointments, [
  DateTime? now,
]) {
  final tomorrow = tomorrowDateString(now);
  final rows = appointments
      .where(
        (a) =>
            a.date == tomorrow &&
            a.status != 'cancelled' &&
            a.status != 'no_show',
      )
      .toList()
    ..sort((a, b) => a.time.compareTo(b.time));
  return rows;
}

/// Ready reminder message for one appointment.
///
/// Example: `تذكير: لديك موعد غداً في عيادة <clinicName> على الساعة 09:30`.
String reminderMessage({required String clinicName, required String time}) {
  return 'تذكير: لديك موعد غداً في عيادة $clinicName على الساعة $time';
}

/// WhatsApp deep link for the reminder, or `''` when the patient has no
/// phone number. The phone is converted to international format first
/// (leading `0` → `213`).
String reminderWhatsAppUrl({
  required String phone,
  required String clinicName,
  required String time,
}) {
  if (phoneToInternational(phone).isEmpty) return '';
  return whatsappUrl(
    phone,
    reminderMessage(clinicName: clinicName, time: time),
  );
}
