import 'package:flutter/material.dart';

import '../../core/utils/date_utils.dart';
import '../../models/patient.dart';
import '../../models/payment.dart';
import '../../models/service.dart';

/// Payment create/edit form (pure widget — no Firestore access).
///
/// Used inside a dialog by [PaymentsScreen]. [patients] and [services] are
/// passed in already loaded; the patient field is searchable by name or
/// phone. Calls [onSubmit] with the filled-in [Payment] (id '' for a new
/// payment, or [initial]'s id when editing) — the caller saves it.
class PaymentForm extends StatefulWidget {
  const PaymentForm({
    super.key,
    this.initial,
    this.patients = const [],
    this.services = const [],
    required this.onSubmit,
  });

  final Payment? initial;
  final List<Patient> patients;
  final List<Service> services;
  final ValueChanged<Payment> onSubmit;

  @override
  State<PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<PaymentForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late final TextEditingController _patientController;
  late String _date;
  late String _method;
  String? _patientId;
  String? _serviceId;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _amountController = TextEditingController(
      text: initial == null
          ? ''
          : (initial.amount == initial.amount.truncateToDouble()
              ? initial.amount.truncate().toString()
              : initial.amount.toString()),
    );
    _noteController = TextEditingController(text: initial?.note ?? '');
    _date = initial?.date ?? todayString();
    _method = initial?.method ?? 'cash';
    _patientId = initial?.patientId;
    _serviceId = initial?.serviceId;
    final patient = _patientId == null
        ? null
        : widget.patients.where((p) => p.id == _patientId).firstOrNull;
    _patientController = TextEditingController(text: patient?.fullName ?? '');
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _patientController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: parseDate(_date) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: const Locale('ar'),
    );
    if (picked != null) {
      setState(() => _date = formatDate(picked));
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final amount = num.tryParse(_amountController.text.trim()) ?? 0;
    widget.onSubmit(
      Payment(
        id: widget.initial?.id ?? '',
        amount: amount,
        date: _date,
        method: _method,
        note: _noteController.text.trim(),
        patientId: _patientId,
        serviceId: _serviceId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              key: const ValueKey('amountField'),
              controller: _amountController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'المبلغ (د.ج) *',
                prefixIcon: Icon(Icons.payments_rounded),
              ),
              validator: (value) {
                final amount = num.tryParse((value ?? '').trim());
                if (amount == null || amount <= 0) {
                  return 'أدخل مبلغاً صحيحاً أكبر من صفر';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.calendar_today_rounded, size: 20),
                const SizedBox(width: 8),
                Text('التاريخ: $_date'),
                const Spacer(),
                TextButton(
                  onPressed: _pickDate,
                  child: const Text('تغيير'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _method,
              decoration: const InputDecoration(
                labelText: 'طريقة الدفع',
                prefixIcon: Icon(Icons.credit_card_rounded),
              ),
              items: const [
                DropdownMenuItem(value: 'cash', child: Text('نقداً')),
                DropdownMenuItem(value: 'card', child: Text('بطاقة')),
                DropdownMenuItem(value: 'transfer', child: Text('تحويل')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _method = value);
              },
            ),
            const SizedBox(height: 12),
            Autocomplete<Patient>(
              displayStringForOption: (p) => p.fullName,
              initialValue: TextEditingValue(text: _patientController.text),
              optionsBuilder: (textEditingValue) {
                final query = textEditingValue.text.trim();
                if (query.isEmpty) return widget.patients;
                return widget.patients.where(
                  (p) =>
                      p.fullName.contains(query) || p.phone.contains(query),
                );
              },
              onSelected: (patient) {
                setState(() => _patientId = patient.id);
              },
              fieldViewBuilder:
                  (context, controller, focusNode, onFieldSubmitted) {
                return TextFormField(
                  controller: controller,
                  focusNode: focusNode,
                  decoration: InputDecoration(
                    labelText: 'المريض (اختياري — ابحث بالاسم أو الهاتف)',
                    prefixIcon: const Icon(Icons.person_rounded),
                    suffixIcon: _patientId == null
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              controller.clear();
                              setState(() => _patientId = null);
                            },
                          ),
                  ),
                  onChanged: (value) {
                    if (value.trim().isEmpty) {
                      setState(() => _patientId = null);
                    }
                  },
                );
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              initialValue: _serviceId,
              decoration: const InputDecoration(
                labelText: 'الخدمة (اختياري)',
                prefixIcon: Icon(Icons.medical_services_rounded),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('بدون خدمة'),
                ),
                for (final service in widget.services)
                  DropdownMenuItem<String?>(
                    value: service.id,
                    child: Text(service.name),
                  ),
              ],
              onChanged: (value) => setState(() => _serviceId = value),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'ملاحظة (اختياري)',
                prefixIcon: Icon(Icons.note_rounded),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _submit,
                child: const Text('حفظ'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
