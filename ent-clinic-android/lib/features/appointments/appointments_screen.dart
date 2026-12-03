import 'package:flutter/material.dart';

import '../../core/widgets/motion.dart';

import '../../core/utils/date_utils.dart';
import '../../core/utils/error_ui.dart';
import '../../models/appointment.dart';
import '../../repositories/appointments_repository.dart';
import '../../repositories/patients_repository.dart';
import '../../repositories/services_repository.dart';
import 'appointment_actions.dart';
import 'appointment_form_screen.dart';
import 'appointment_logic.dart';

/// Day view of appointments.
///
/// Date navigation (previous / next day, date picker, "today" button), a
/// waiting indicator (arrived / in_consult today), status filter chips,
/// and the day's appointments sorted by time. Tapping a row opens the
/// actions sheet (status flow, edit, delete).
class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({
    super.key,
    this.appointmentsRepository,
    this.patientsRepository,
    this.servicesRepository,
  });

  final AppointmentsRepository? appointmentsRepository;
  final PatientsRepository? patientsRepository;
  final ServicesRepository? servicesRepository;

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  late final AppointmentsRepository _appointmentsRepository =
      widget.appointmentsRepository ?? FirestoreAppointmentsRepository();
  late final PatientsRepository _patientsRepository =
      widget.patientsRepository ?? FirestorePatientsRepository();
  late final ServicesRepository _servicesRepository =
      widget.servicesRepository ?? FirestoreServicesRepository();
  DateTime _selectedDay = DateTime.now();
  String _statusFilter = 'all';
  Stream<List<Appointment>>? _stream;
  Object? _streamError;
  Map<String, String> _patientNames = {};
  Map<String, String> _serviceNames = {};

  String get _selectedDateString => formatDate(_selectedDay);

  @override
  void initState() {
    super.initState();
    _subscribe();
    _loadLookups();
  }

  void _subscribe() {
    setState(() => _streamError = null);
    try {
      _stream =
          _appointmentsRepository.watchByDate(_selectedDateString);
    } catch (e) {
      // watchByDate() throws synchronously when Firebase is unavailable.
      setState(() => _streamError = e);
    }
  }

  Future<void> _loadLookups() async {
    try {
      final patients = await _patientsRepository.getAll();
      final services = await _servicesRepository.getAll();
      if (!mounted) return;
      setState(() {
        _patientNames = {
          for (final p in patients) p.id: p.fullName,
        };
        _serviceNames = {
          for (final s in services) s.id: s.name,
        };
      });
    } catch (e) {
      // Names are display-only; the appointments still load. The failure
      // is shown honestly instead of silently hiding names.
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  void _changeDay(int days) {
    setState(() => _selectedDay = _selectedDay.add(Duration(days: days)));
    _subscribe();
  }

  void _goToday() {
    setState(() => _selectedDay = DateTime.now());
    _subscribe();
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      locale: const Locale('ar'),
    );
    if (picked != null) {
      setState(() => _selectedDay = picked);
      _subscribe();
    }
  }

  Future<void> _openForm() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AppointmentFormScreen(
          appointmentsRepository: _appointmentsRepository,
          patientsRepository: _patientsRepository,
          servicesRepository: _servicesRepository,
        ),
      ),
    );
  }

  String _formatDayLabel() {
    final today = todayString();
    if (_selectedDateString == today) return 'اليوم';
    const weekdays = [
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    return '${weekdays[_selectedDay.weekday - 1]} ${_selectedDay.day}/${_selectedDay.month}/${_selectedDay.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _buildDayNavigator(),
          _buildFilterChips(),
          Expanded(child: _buildList()),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openForm,
        icon: const Icon(Icons.add_rounded),
        label: const Text('حجز موعد'),
      ),
    );
  }

  Widget _buildDayNavigator() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_right_rounded),
            tooltip: 'اليوم السابق',
            onPressed: () => _changeDay(-1),
          ),
          Expanded(
            child: InkWell(
              onTap: _pickDay,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  _formatDayLabel(),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded),
            tooltip: 'اليوم التالي',
            onPressed: () => _changeDay(1),
          ),
          TextButton(
            onPressed: _goToday,
            child: const Text('اليوم'),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    const filters = [
      ('all', 'الكل'),
      ('booked', 'محجوز'),
      ('arrived', 'حضر'),
      ('in_consult', 'عند الطبيب'),
      ('done', 'مكتمل'),
      ('cancelled', 'ملغي'),
      ('no_show', 'لم يحضر'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: filters
            .map(
              (f) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FilterChip(
                  label: Text(f.$2),
                  selected: _statusFilter == f.$1,
                  onSelected: (_) => setState(() => _statusFilter = f.$1),
                ),
              ),
            )
            .toList(),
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
    return StreamBuilder<List<Appointment>>(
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
        final all = snapshot.data ?? const <Appointment>[];
        final waiting = countWaiting(all);
        final appointments = filterAppointmentsByStatus(all, _statusFilter);
        if (all.isEmpty) {
          return const _EmptyView(
            message: 'لا توجد مواعيد في هذا اليوم.\nاضغط «حجز موعد» لإضافة موعد جديد.',
          );
        }
        return Column(
          children: [
            if (waiting > 0)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.hourglass_top_rounded,
                      color: Colors.orange,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'في الانتظار: $waiting مريض',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.orange,
                      ),
                    ),
                  ],
                ),
              ),
            if (appointments.isEmpty)
              const Expanded(
                child: _EmptyView(message: 'لا توجد مواعيد بهذه الحالة.'),
              )
            else
              Expanded(
                child: ListView.builder(
                  itemCount: appointments.length,
                  itemBuilder: (context, index) {
                    final appointment = appointments[index];
                    final patientName =
                        _patientNames[appointment.patientId] ??
                            'مريض غير معروف';
                    final serviceName = appointment.serviceId == null
                        ? null
                        : _serviceNames[appointment.serviceId];
                    return Entrance(index: index, child: _AppointmentTile(
                      appointment: appointment,
                      patientName: patientName,
                      serviceName: serviceName,
                      onTap: () => showAppointmentActions(
                        context,
                        appointment: appointment,
                        appointmentsRepository:
                            _appointmentsRepository,
                        patientName: patientName,
                        serviceName: serviceName,
                      ),
                    ));
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AppointmentTile extends StatelessWidget {
  const _AppointmentTile({
    required this.appointment,
    required this.patientName,
    required this.serviceName,
    required this.onTap,
  });

  final Appointment appointment;
  final String patientName;
  final String? serviceName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final detail = [
      if (appointment.reason.isNotEmpty) appointment.reason,
      if (serviceName != null && serviceName!.isNotEmpty) serviceName!,
    ].join('  •  ');
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          child: Text(
            appointment.time,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(
          patientName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: detail.isEmpty ? null : Text(detail),
        trailing: AppointmentStatusChip(status: appointment.status),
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
