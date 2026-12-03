import 'package:flutter/material.dart';

import '../../core/widgets/motion.dart';

import '../../core/errors/firebase_unavailable_exception.dart';
import '../../core/utils/error_ui.dart';
import '../../core/utils/format_utils.dart';
import '../../models/service.dart';
import '../../repositories/appointments_repository.dart';
import '../../repositories/payments_repository.dart';
import '../../repositories/services_repository.dart';
import 'common_services.dart';

/// Services screen: editable price list + one-tap common ENT services.
///
/// Starts empty — no fake data. All prices are in Algerian dinar (د.ج) and
/// editable from the list; the common-services defaults are just starting
/// values the user can change.
///
/// A service cannot be deleted while it is referenced by existing
/// appointments or payments — the user sees an Arabic explanation instead.
/// (Visits do not store a service reference, so they cannot block deletion.)
class ServicesScreen extends StatefulWidget {
  const ServicesScreen({
    super.key,
    this.servicesRepository,
    this.paymentsRepository,
    this.appointmentsRepository,
  });

  final ServicesRepository? servicesRepository;
  final PaymentsRepository? paymentsRepository;
  final AppointmentsRepository? appointmentsRepository;

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  late final ServicesRepository _services;
  late final PaymentsRepository _payments;
  late final AppointmentsRepository _appointments;

  @override
  void initState() {
    super.initState();
    _services = widget.servicesRepository ?? FirestoreServicesRepository();
    _payments = widget.paymentsRepository ?? FirestorePaymentsRepository();
    _appointments =
        widget.appointmentsRepository ?? FirestoreAppointmentsRepository();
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

  Future<void> _openForm({Service? initial}) async {
    final nameController =
        TextEditingController(text: initial?.name ?? '');
    final priceController = TextEditingController(
      text: initial == null ? '' : initial.price.toString(),
    );
    final durationController = TextEditingController(
      text: (initial?.durationMin ?? 20).toString(),
    );
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(initial == null ? 'إضافة خدمة' : 'تعديل خدمة'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'اسم الخدمة *',
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? 'أدخل اسم الخدمة'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: priceController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'السعر (د.ج) *',
                    ),
                    validator: (value) {
                      final price = num.tryParse((value ?? '').trim());
                      if (price == null || price < 0) {
                        return 'أدخل سعراً صحيحاً (صفر أو أكثر)';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: durationController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'المدة (دقيقة)',
                    ),
                    validator: (value) {
                      final minutes = int.tryParse((value ?? '').trim());
                      if (minutes == null || minutes <= 0) {
                        return 'أدخل مدة صحيحة بالدقائق';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.of(dialogContext).pop(true);
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        );
      },
    );
    if (saved != true) return;
    final service = Service(
      id: initial?.id ?? '',
      name: nameController.text.trim(),
      price: num.tryParse(priceController.text.trim()) ?? 0,
      durationMin: int.tryParse(durationController.text.trim()) ?? 20,
    );
    try {
      if (initial == null) {
        await _services.add(service);
        await showSuccessCheck(context, 'تمت إضافة الخدمة');
      } else {
        await _services.update(service);
        await showSuccessCheck(context, 'تم تعديل الخدمة');
      }
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _addCommonService(
    CommonService common,
    List<Service> existing,
  ) async {
    if (isCommonServiceAlreadyAdded(
      common.name,
      existing.map((s) => s.name),
    )) {
      return;
    }
    try {
      await _services.add(
        Service(
          id: '',
          name: common.name,
          price: common.price,
          durationMin: common.durationMin,
        ),
      );
      await showSuccessCheck(context, 'تمت إضافة «${common.name}»');
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _confirmDelete(Service service) async {
    // Refuse deletion while the service is still referenced.
    try {
      final payments = await _payments.getByService(service.id);
      final appointments = await _appointments.getByService(service.id);
      if (!mounted) return;
      if (payments.isNotEmpty || appointments.isNotEmpty) {
        final reasons = <String>[];
        if (payments.isNotEmpty) {
          reasons.add('${payments.length} دفعة');
        }
        if (appointments.isNotEmpty) {
          reasons.add('${appointments.length} موعد');
        }
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('تعذّر حذف الخدمة'),
            content: Text(
              'هذه الخدمة مستخدمة في ${reasons.join(' و ')}، لذلك لا يمكن حذفها. '
              'احذف أو غيّر تلك السجلات أولاً، أو اترك الخدمة في القائمة.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('حسناً'),
              ),
            ],
          ),
        );
        return;
      }
    } on FirebaseUnavailableException catch (e) {
      _snack(e.message);
      return;
    } catch (e) {
      _showError(e);
      return;
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الخدمة'),
        content: Text('هل أنت متأكد من حذف خدمة «${service.name}»؟'),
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
      await _services.delete(service.id);
      await showSuccessCheck(context, 'تم حذف الخدمة');
    } catch (e) {
      _showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('خدمة جديدة'),
      ),
      body: StreamBuilder<List<Service>>(
        stream: _servicesStream(),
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
                          : 'تعذّر تحميل الخدمات: $error',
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
          final services = snapshot.data ?? [];
          return ListView(
            padding: const EdgeInsets.only(bottom: 80),
            children: [
              Card(
                margin: const EdgeInsets.all(12),
                child: ExpansionTile(
                  title: const Text(
                    'خدمات شائعة',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: const Text(
                    'أضفها بنقرة واحدة — الأسعار افتراضية بالدينار ويمكن تعديلها من القائمة',
                  ),
                  children: [
                    for (final common in commonServices)
                      Builder(
                        builder: (context) {
                          final alreadyAdded =
                              isCommonServiceAlreadyAdded(
                            common.name,
                            services.map((s) => s.name),
                          );
                          return ListTile(
                            title: Text(common.name),
                            subtitle: Text(
                              '${formatCurrency(common.price)} • ${common.durationMin} دقيقة',
                            ),
                            trailing: alreadyAdded
                                ? const Chip(label: Text('موجودة'))
                                : OutlinedButton(
                                    onPressed: () => _addCommonService(
                                      common,
                                      services,
                                    ),
                                    child: const Text('إضافة'),
                                  ),
                          );
                        },
                      ),
                  ],
                ),
              ),
              if (services.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'لا توجد خدمات بعد — أضف خدمة جديدة أو اختر من الخدمات الشائعة أعلاه',
                    textAlign: TextAlign.center,
                  ),
                )
              else
                for (final service in services)
                  Entrance(index: services.indexOf(service), child: Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.medical_services_rounded),
                      ),
                      title: Text(
                        service.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${formatCurrency(service.price)} • ${service.durationMin} دقيقة',
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'edit') {
                            _openForm(initial: service);
                          } else if (value == 'delete') {
                            _confirmDelete(service);
                          }
                        },
                        itemBuilder: (context) => const [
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
                  )),
            ],
          );
        },
      ),
    );
  }

  Stream<List<Service>> _servicesStream() {
    try {
      return _services.watchAll();
    } on FirebaseUnavailableException catch (e) {
      return Stream.error(e);
    }
  }
}
