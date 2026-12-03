import 'package:ent_clinic/models/appointment.dart';
import 'package:ent_clinic/models/attachment.dart';
import 'package:ent_clinic/models/payment.dart';
import 'package:ent_clinic/models/visit.dart';
import 'package:ent_clinic/repositories/repositories.dart';
import 'package:flutter_test/flutter_test.dart';

/// In-memory ordering tests (v1.0.4).
///
/// Firestore queries in this app stay single-field (a where() only, or a
/// single orderBy() only) so no composite index is ever required, and
/// multi-field ordering is done in memory by the static comparators on
/// each repository class. These tests verify those exact comparators —
/// the same code the rewritten queries call — return lists in the right
/// order. A fake Firestore is not available in this environment (no
/// fake_cloud_firestore in the pub cache), so the comparators, not the
/// Firestore fetch, are what is tested here.

Appointment _appt(String id, String date, String time) =>
    Appointment(id: id, patientId: 'p1', date: date, time: time);

void main() {
  group('appointments ordering', () {
    test('compareByDateTime sorts by date then time (oldest first)', () {
      final list = [
        _appt('c', '2026-12-03', '09:00'),
        _appt('a', '2026-12-01', '11:30'),
        _appt('d', '2026-12-03', '08:00'),
        _appt('b', '2026-12-01', '09:00'),
        _appt('e', '2026-12-02', '15:00'),
      ]..sort(FirestoreAppointmentsRepository.compareByDateTime);
      expect(list.map((a) => a.id).toList(), ['b', 'a', 'e', 'd', 'c']);
    });

    test('compareByTime sorts one day by time (earliest first)', () {
      final list = [
        _appt('c', '2026-12-03', '14:00'),
        _appt('a', '2026-12-03', '08:30'),
        _appt('b', '2026-12-03', '10:00'),
      ]..sort(FirestoreAppointmentsRepository.compareByTime);
      expect(list.map((a) => a.id).toList(), ['a', 'b', 'c']);
    });

    test('compareByDateTimeDesc sorts newest first, latest time first',
        () {
      final list = [
        _appt('b', '2026-12-01', '09:00'),
        _appt('a', '2026-12-01', '11:30'),
        _appt('c', '2026-12-03', '09:00'),
        _appt('d', '2026-12-03', '08:00'),
        _appt('e', '2026-12-02', '15:00'),
      ]..sort(FirestoreAppointmentsRepository.compareByDateTimeDesc);
      expect(list.map((a) => a.id).toList(), ['c', 'd', 'e', 'a', 'b']);
    });
  });

  group('visits ordering', () {
    test('compareByDateDesc sorts newest first', () {
      final list = [
        const Visit(id: 'a', patientId: 'p1', date: '2026-11-30'),
        const Visit(id: 'b', patientId: 'p1', date: '2026-12-03'),
        const Visit(id: 'c', patientId: 'p1', date: '2026-12-01'),
      ]..sort(FirestoreVisitsRepository.compareByDateDesc);
      expect(list.map((v) => v.id).toList(), ['b', 'c', 'a']);
    });
  });

  group('payments ordering', () {
    test('compareByDateDesc sorts newest first', () {
      final list = [
        const Payment(id: 'a', amount: 100, date: '2026-12-01'),
        const Payment(id: 'b', amount: 200, date: '2026-12-03'),
        const Payment(id: 'c', amount: 300, date: '2026-12-02'),
      ]..sort(FirestorePaymentsRepository.compareByDateDesc);
      expect(list.map((p) => p.id).toList(), ['b', 'c', 'a']);
    });
  });

  group('attachments ordering', () {
    test('compareByCreatedAtDesc sorts newest first', () {
      final list = [
        const Attachment(
          id: 'a',
          patientId: 'p1',
          fileName: 'a.png',
          createdAt: '2026-12-01T09:00:00',
        ),
        const Attachment(
          id: 'b',
          patientId: 'p1',
          fileName: 'b.png',
          createdAt: '2026-12-03T18:30:00',
        ),
        const Attachment(
          id: 'c',
          patientId: 'p1',
          fileName: 'c.png',
          createdAt: '2026-12-03T08:00:00',
        ),
      ]..sort(FirestoreAttachmentsRepository.compareByCreatedAtDesc);
      expect(list.map((a) => a.id).toList(), ['b', 'c', 'a']);
    });
  });
}
