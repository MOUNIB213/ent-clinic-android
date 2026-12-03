import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/widgets/motion.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/errors/firebase_unavailable_exception.dart';
import '../../core/utils/error_ui.dart';
import '../../core/utils/format_utils.dart';
import '../../models/clinic_settings.dart';
import '../../models/patient.dart';
import '../../models/payment.dart';
import '../../models/service.dart';
import '../../repositories/patients_repository.dart';
import '../../repositories/payments_repository.dart';
import '../../repositories/services_repository.dart';
import '../../repositories/settings_repository.dart';
import 'payment_form.dart';
import 'payments_helpers.dart';
import 'receipt_view.dart';

/// Payments screen: record / list / edit / delete payments, period totals,
/// receipts (print / save PDF / share) and CSV export.
///
/// Starts empty — no fake data. All Firestore errors surface as honest
/// Arabic messages; repositories throw [FirebaseUnavailableException] when
/// Firebase is not initialized.
class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({
    super.key,
    this.paymentsRepository,
    this.patientsRepository,
    this.servicesRepository,
    this.settingsRepository,
  });

  final PaymentsRepository? paymentsRepository;
  final PatientsRepository? patientsRepository;
  final ServicesRepository? servicesRepository;
  final SettingsRepository? settingsRepository;

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  late final PaymentsRepository _payments;
  late final PatientsRepository _patientsRepo;
  late final ServicesRepository _servicesRepo;
  late final SettingsRepository _settingsRepo;

  PaymentPeriod _period = PaymentPeriod.month;
  DateTime _customFrom = DateTime.now();
  DateTime _customTo = DateTime.now();

  List<Patient> _patients = [];
  List<Service> _services = [];
  String _currency = 'د.ج';
  String _clinicName = 'عيادة الأنف والأذن والحنجرة';
  String _doctorName = '';
  String _clinicPhone = '';
  String _clinicAddress = '';
  String? _lookupError;

  @override
  void initState() {
    super.initState();
    _payments = widget.paymentsRepository ?? FirestorePaymentsRepository();
    _patientsRepo = widget.patientsRepository ?? FirestorePatientsRepository();
    _servicesRepo = widget.servicesRepository ?? FirestoreServicesRepository();
    _settingsRepo = widget.settingsRepository ?? FirestoreSettingsRepository();
    _loadLookups();
  }

  Future<void> _loadLookups() async {
    try {
      final results = await Future.wait([
        _patientsRepo.getAll(),
        _servicesRepo.getAll(),
        _settingsRepo.get(),
      ]);
      if (!mounted) return;
      setState(() {
        _patients = results[0] as List<Patient>;
        _services = results[1] as List<Service>;
        final settings = results[2] as ClinicSettings;
        _currency = settings.currency;
        _clinicName = settings.clinicName;
        _doctorName = settings.doctorName;
        _clinicPhone = settings.phone;
        _clinicAddress = settings.address;
        _lookupError = null;
      });
    } on FirebaseUnavailableException catch (e) {
      if (mounted) setState(() => _lookupError = e.message);
    } catch (e) {
      if (mounted) setState(() => _lookupError = 'تعذّر تحميل البيانات: $e');
    }
  }

  ({String from, String to}) get _range => paymentPeriodRange(
        _period,
        customFrom: _customFrom,
        customTo: _customTo,
      );

  String _patientName(String? id) {
    if (id == null) return '';
    return _patients.where((p) => p.id == id).firstOrNull?.fullName ?? '';
  }

  String _serviceName(String? id) {
    if (id == null) return '';
    return _services.where((s) => s.id == id).firstOrNull?.name ?? '';
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _showError(Object error) {
    if (error is FirebaseUnavailableException) {
      _snack(error.message);
    } else {
      _snack('حدث خطأ: $error');
    }
  }

  Future<void> _openForm({Payment? initial}) async {
    await _loadLookups();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(initial == null ? 'إضافة دفعة' : 'تعديل دفعة'),
          content: PaymentForm(
            initial: initial,
            patients: _patients,
            services: _services,
            onSubmit: (draft) async {
              Navigator.of(dialogContext).pop();
              try {
                if (initial == null) {
                  await _payments.add(draft);
                  await showSuccessCheck(context, 'تم تسجيل الدفعة');
                } else {
                  await _payments.update(draft);
                  await showSuccessCheck(context, 'تم تعديل الدفعة');
                }
              } catch (e) {
                _showError(e);
              }
            },
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(Payment payment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الدفعة'),
        content: Text(
          'هل أنت متأكد من حذف هذه الدفعة (${formatCurrency(payment.amount, currency: _currency)})؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('حذف', style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _payments.delete(payment.id);
      await showSuccessCheck(context, 'تم حذف الدفعة');
    } catch (e) {
      _showError(e);
    }
  }

  void _openReceipt(Payment payment) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إيصال دفع'),
        content: ReceiptView(
          payment: payment,
          clinicName: _clinicName,
          doctorName: _doctorName,
          clinicPhone: _clinicPhone,
          clinicAddress: _clinicAddress,
          currency: _currency,
          patientName: _patientName(payment.patientId),
          serviceName: _serviceName(payment.serviceId),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportCsv(List<Payment> filtered) async {
    if (filtered.isEmpty) {
      _snack('لا توجد مدفوعات في الفترة المحددة لتصديرها');
      return;
    }
    try {
      final csv = buildPaymentsCsv(
        filtered,
        patientNames: {for (final p in _patients) p.id: p.fullName},
        serviceNames: {for (final s in _services) s.id: s.name},
      );
      final dir = await getTemporaryDirectory();
      final range = _range;
      final file = File(
        '${dir.path}/مدفوعات-${range.from}_${range.to}.csv',
      );
      // UTF-8 BOM so Excel renders Arabic correctly.
      await file.writeAsString('\uFEFF$csv');
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)]),
      );
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _pickCustomDate({required bool isFrom}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _customFrom : _customTo,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: const Locale('ar'),
    );
    if (picked != null) {
      setState(() {
        if (isFrom) {
          _customFrom = picked;
          if (_customTo.isBefore(_customFrom)) _customTo = _customFrom;
        } else {
          _customTo = picked;
          if (_customFrom.isAfter(_customTo)) _customFrom = _customTo;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final range = _range;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('دفعة جديدة'),
      ),
      body: StreamBuilder<List<Payment>>(
        stream: _paymentsStream(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final error = snapshot.error;
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.cloud_off_rounded, size: 48, color: Theme.of(context).colorScheme.onSurfaceVariant),
                    const SizedBox(height: 12),
                    Text(
                      error is FirebaseUnavailableException
                          ? error.message
                          : 'تعذّر تحميل المدفوعات: $error',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => setState(() {}),
                      child: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final all = snapshot.data ?? [];
          final filtered = filterPaymentsByPeriod(all, range.from, range.to);
          final total = totalPayments(filtered);
          return Column(
            children: [
              if (_lookupError != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  color: Colors.orange.withValues(alpha: 0.16),
                  child: Text(_lookupError!, textAlign: TextAlign.center),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final period in PaymentPeriod.values)
                      ChoiceChip(
                        label: Text(paymentPeriodLabels[period]!),
                        selected: _period == period,
                        onSelected: (_) =>
                            setState(() => _period = period),
                      ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          final all = await _payments.getByDateRange(
                            range.from,
                            range.to,
                          );
                          await _exportCsv(all);
                        } catch (e) {
                          _showError(e);
                        }
                      },
                      icon:
                          const Icon(Icons.file_download_rounded, size: 18),
                      label: const Text('تصدير CSV'),
                    ),
                  ],
                ),
              ),
              if (_period == PaymentPeriod.custom)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _pickCustomDate(isFrom: true),
                          child: Text('من: ${range.from}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _pickCustomDate(isFrom: false),
                          child: Text('إلى: ${range.to}'),
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Card(
                  color: Theme.of(context).colorScheme.primary,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'المجموع (${paymentPeriodLabels[_period]})',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          formatCurrency(total, currency: _currency),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Text(
                      'عدد الدفعات: ${filtered.length}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const Spacer(),
                    Text(
                      '${range.from} ← ${range.to}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: filtered.isEmpty
                    ? const Center(
                        child: Text(
                          'لا توجد مدفوعات في هذه الفترة بعد',
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final payment = filtered[index];
                          final patientName =
                              _patientName(payment.patientId);
                          final serviceName =
                              _serviceName(payment.serviceId);
                          return Entrance(index: index, child: Card(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            child: ListTile(
                              leading: CircleAvatar(
                                child: Text(
                                  paymentMethodLabel(payment.method)[0],
                                ),
                              ),
                              title: Text(
                                formatCurrency(
                                  payment.amount,
                                  currency: _currency,
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                [
                                  payment.date,
                                  if (patientName.isNotEmpty) patientName,
                                  if (serviceName.isNotEmpty) serviceName,
                                  paymentMethodLabel(payment.method),
                                  if (payment.note.isNotEmpty) payment.note,
                                ].join(' • '),
                              ),
                              trailing: PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'receipt') {
                                    _openReceipt(payment);
                                  } else if (value == 'edit') {
                                    _openForm(initial: payment);
                                  } else if (value == 'delete') {
                                    _confirmDelete(payment);
                                  }
                                },
                                itemBuilder: (context) => const [
                                  PopupMenuItem(
                                    value: 'receipt',
                                    child: Text('عرض الإيصال'),
                                  ),
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('تعديل'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('حذف'),
                                  ),
                                ],
                              ),
                            ),
                          ));
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Stream<List<Payment>> _paymentsStream() {
    try {
      return _payments.watchAll();
    } on FirebaseUnavailableException catch (e) {
      return Stream.error(e);
    }
  }
}
