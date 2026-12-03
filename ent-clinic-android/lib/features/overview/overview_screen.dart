import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/widgets/motion.dart';

import '../../core/errors/firebase_unavailable_exception.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/error_ui.dart';
import '../../core/utils/format_utils.dart';
import '../../models/appointment.dart';
import '../../models/patient.dart';
import '../../models/payment.dart';
import '../../models/service.dart';
import '../../models/visit.dart';
import '../../repositories/appointments_repository.dart';
import '../../repositories/patients_repository.dart';
import '../../repositories/payments_repository.dart';
import '../../repositories/services_repository.dart';
import '../../repositories/visits_repository.dart';
import '../appointments/appointment_actions.dart';
import '../appointments/appointment_form_screen.dart';
import '../appointments/appointment_logic.dart';
import '../patients/patient_form_screen.dart';
import '../payments/payment_form.dart';
import '../payments/payments_screen.dart';
import '../reports/reminders_screen.dart';
import '../visits/visit_form_screen.dart';
import 'overview_logic.dart';

/// Home / overview screen: today's stats, live waiting list, today's
/// appointments, 7-day revenue chart, quick actions and a link to
/// tomorrow's reminders.
///
/// Today's appointments come from a live stream ([watchByDate]) so the
/// waiting list updates as statuses change; visits, payments and patients
/// are loaded once (and reloaded after returning from a quick-action
/// screen). All aggregation lives in [overview_logic.dart] (pure, tested).
class OverviewScreen extends StatefulWidget {
  const OverviewScreen({
    super.key,
    this.appointmentsRepository,
    this.patientsRepository,
    this.visitsRepository,
    this.paymentsRepository,
    this.servicesRepository,
  });

  final AppointmentsRepository? appointmentsRepository;
  final PatientsRepository? patientsRepository;
  final VisitsRepository? visitsRepository;
  final PaymentsRepository? paymentsRepository;
  final ServicesRepository? servicesRepository;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  late final AppointmentsRepository _appointments =
      widget.appointmentsRepository ?? FirestoreAppointmentsRepository();
  late final PatientsRepository _patients =
      widget.patientsRepository ?? const FirestorePatientsRepository();
  late final VisitsRepository _visits =
      widget.visitsRepository ?? const FirestoreVisitsRepository();
  late final PaymentsRepository _payments =
      widget.paymentsRepository ?? FirestorePaymentsRepository();
  late final ServicesRepository _services =
      widget.servicesRepository ?? FirestoreServicesRepository();

  List<Visit> _visitsToday = [];
  List<Payment> _paymentsWeek = [];
  Map<String, Patient> _patientsById = {};
  List<Service> _servicesList = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final today = todayString();
      final weekAgo = formatDate(
        DateTime.now().subtract(const Duration(days: 6)),
      );
      final results = await Future.wait([
        _visits.getByDate(today),
        _payments.getByDateRange(weekAgo, today),
        _patients.getAll(),
        _services.getAll(),
      ]);
      if (!mounted) return;
      setState(() {
        _visitsToday = results[0] as List<Visit>;
        _paymentsWeek = results[1] as List<Payment>;
        _patientsById = {
          for (final p in results[2] as List<Patient>) p.id: p,
        };
        _servicesList = results[3] as List<Service>;
        _loading = false;
      });
    } on FirebaseUnavailableException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'تعذّر تحميل بيانات اليوم: $e';
          _loading = false;
        });
      }
    }
  }

  String _patientName(String patientId) =>
      _patientsById[patientId]?.fullName ?? 'مريض';

  Future<void> _openNewPatient() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PatientFormScreen()),
    );
    await _load();
  }

  Future<void> _openNewAppointment() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AppointmentFormScreen()),
    );
    await _load();
  }

  Future<void> _openNewVisit() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const VisitFormScreen()),
    );
    await _load();
  }

  Future<void> _openNewPayment() async {
    final patients = _patientsById.values.toList();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('دفعة جديدة'),
        content: PaymentForm(
          patients: patients,
          services: _servicesList,
          onSubmit: (payment) async {
            try {
              await _payments.add(payment);
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
              }
              await _load();
              if (mounted) {
                await showSuccessCheck(context, 'تم تسجيل الدفعة.');
              }
            } catch (e) {
              if (mounted) showErrorSnackBar(context, e);
            }
          },
        ),
      ),
    );
  }

  void _openPayments() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PaymentsScreen()),
    );
  }

  void _openReminders() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const RemindersScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = todayString();
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: StreamBuilder<List<Appointment>>(
          stream: _appointments.watchByDate(today),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _ErrorCard(
                    message: friendlyErrorMessage(snapshot.error!),
                    onRetry: _load,
                  ),
                ],
              );
            }
            final appointments = snapshot.data ?? const <Appointment>[];
            final paymentsToday =
                _paymentsWeek.where((p) => p.date == today).toList();
            final stats = todayStats(
              appointments: appointments,
              visits: _visitsToday,
              payments: paymentsToday,
            );
            final waiting = waitingAppointments(appointments);
            final revenue = revenueLast7Days(_paymentsWeek);

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null)
                  _ErrorCard(message: _error!, onRetry: _load),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                // ---- Today's stats ----
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.2,
                  children: [
                    Entrance(index: 0, child: _StatCard(
                      label: 'مواعيد اليوم',
                      value: '${stats.appointmentsCount}',
                      icon: Icons.calendar_month_rounded,
                    )),
                    Entrance(index: 1, child: _StatCard(
                      label: 'مرضى تمت معاينتهم',
                      value: '${stats.completedVisits}',
                      icon: Icons.medical_services_rounded,
                    )),
                    Entrance(index: 2, child: _StatCard(
                      label: 'مداخيل اليوم',
                      value: formatCurrency(stats.todayRevenue),
                      icon: Icons.payments_rounded,
                    )),
                    Entrance(index: 3, child: _StatCard(
                      label: 'في الانتظار',
                      value: '${stats.waitingCount}',
                      icon: Icons.hourglass_top_rounded,
                    )),
                  ],
                ),
                const SizedBox(height: 20),
                // ---- Quick actions ----
                Text(
                  'إجراءات سريعة',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Entrance(index: 0, child: _QuickAction(
                        label: 'مريض جديد',
                        icon: Icons.person_add_rounded,
                        onTap: _openNewPatient,
                      )),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Entrance(index: 1, child: _QuickAction(
                        label: 'موعد جديد',
                        icon: Icons.calendar_today_rounded,
                        onTap: _openNewAppointment,
                      )),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Entrance(index: 2, child: _QuickAction(
                        label: 'استشارة جديدة',
                        icon: Icons.medical_services_rounded,
                        onTap: _openNewVisit,
                      )),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Entrance(index: 3, child: _QuickAction(
                        label: 'دفعة جديدة',
                        icon: Icons.payments_rounded,
                        onTap: _openNewPayment,
                      )),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // ---- Live waiting list ----
                Text(
                  'قائمة الانتظار الآن',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (waiting.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('لا يوجد مرضى في الانتظار حالياً.'),
                    ),
                  )
                else
                  ...waiting.asMap().entries.map((entry) {
                    final appointment = entry.value;
                    final minutes = waitMinutes(appointment);
                    return Entrance(index: entry.key, child: Card(
                      margin: const EdgeInsets.only(bottom: 6),
                      child: ListTile(
                        leading: const Icon(Icons.hourglass_top_rounded),
                        title: Text(_patientName(appointment.patientId)),
                        subtitle: Text(
                          'الموعد: ${appointment.time}  •  ${appointmentStatusLabel(appointment.status)}',
                        ),
                        trailing: Text(
                          minutes == null ? '—' : '$minutes د',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        onTap: () => showAppointmentActions(
                          context,
                          appointment: appointment,
                          appointmentsRepository: _appointments,
                          patientName: _patientName(appointment.patientId),
                        ),
                      ),
                    ));
                  }),
                const SizedBox(height: 20),
                // ---- Today's appointments ----
                Text(
                  'مواعيد اليوم',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (appointments.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('لا توجد مواعيد اليوم.'),
                    ),
                  )
                else
                  ...appointments.asMap().entries.map((entry) {
                    final appointment = entry.value;
                    return Entrance(index: entry.key, child: Card(
                      margin: const EdgeInsets.only(bottom: 6),
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Text(
                            appointment.time,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(_patientName(appointment.patientId)),
                        subtitle: Text(
                          appointment.reason.isNotEmpty
                              ? appointment.reason
                              : appointmentStatusLabel(appointment.status),
                        ),
                        trailing: AppointmentStatusChip(
                          status: appointment.status,
                        ),
                        onTap: () => showAppointmentActions(
                          context,
                          appointment: appointment,
                          appointmentsRepository: _appointments,
                          patientName: _patientName(appointment.patientId),
                        ),
                      ),
                    ));
                  }),
                const SizedBox(height: 20),
                // ---- 7-day revenue chart ----
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'مداخيل آخر 7 أيام',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    TextButton(
                      onPressed: _openPayments,
                      child: const Text('كل المدفوعات'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
                    child: SizedBox(
                      height: 180,
                      child: _RevenueChart(days: revenue),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                // ---- Tomorrow's reminders ----
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.notifications_active_rounded),
                    title: const Text('تذكير مواعيد الغد'),
                    subtitle: const Text(
                      'أرسل تذكيراً عبر واتساب لمرضى الغد.',
                    ),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: _openReminders,
                  ),
                ),
                const SizedBox(height: 16),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(icon, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _RevenueChart extends StatelessWidget {
  const _RevenueChart({required this.days});

  final List<DayRevenue> days;

  @override
  Widget build(BuildContext context) {
    final maxAmount = days.fold<num>(
      0,
      (max, d) => d.amount > max ? d.amount : max,
    );
    return BarChart(
      BarChartData(
        maxY: maxAmount == 0 ? 10 : maxAmount.toDouble() * 1.2,
        barGroups: [
          for (var i = 0; i < days.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: days[i].amount.toDouble(),
                  color: Theme.of(context).colorScheme.primary,
                  width: 18,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ],
            ),
        ],
        titlesData: FlTitlesData(
          show: true,
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= days.length) {
                  return const SizedBox.shrink();
                }
                final parsed = parseDate(days[index].date);
                final label = parsed == null
                    ? days[index].date
                    : '${parsed.day}/${parsed.month}';
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(label, style: const TextStyle(fontSize: 11)),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        gridData: const FlGridData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              if (groupIndex < 0 || groupIndex >= days.length) return null;
              return BarTooltipItem(
                '${days[groupIndex].date}\n${formatCurrency(days[groupIndex].amount)}',
                const TextStyle(color: Colors.white),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: onRetry,
              child: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }
}
