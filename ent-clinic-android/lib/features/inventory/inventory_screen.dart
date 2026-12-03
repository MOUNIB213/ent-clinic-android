import 'package:flutter/material.dart';

import '../../core/widgets/motion.dart';

import '../../core/errors/firebase_unavailable_exception.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/error_ui.dart';
import '../../models/inventory_item.dart';
import '../../repositories/inventory_repository.dart';
import 'inventory_alerts.dart';

/// Inventory screen: medicines / supplies with quantities, expiry dates,
/// low-stock and expiry alerts, search + category filter, and quick
/// quantity adjustment.
///
/// Starts empty — no fake data. Firestore errors surface as honest Arabic
/// messages.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key, this.inventoryRepository});

  final InventoryRepository? inventoryRepository;

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  late final InventoryRepository _inventory;

  String _query = '';
  String _category = 'all';
  bool _alertsOnly = false;

  @override
  void initState() {
    super.initState();
    _inventory =
        widget.inventoryRepository ?? FirestoreInventoryRepository();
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

  Future<void> _adjustQuantity(InventoryItem item, int delta) async {
    final next = item.quantity + delta;
    if (next < 0) return;
    try {
      await _inventory.update(item.copyWith(quantity: next));
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _setQuantity(InventoryItem item) async {
    final controller =
        TextEditingController(text: item.quantity.toString());
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('تحديد الكمية — ${item.name}'),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'الكمية${item.unit.isEmpty ? '' : ' (${item.unit})'}',
              ),
              validator: (value) {
                final quantity = int.tryParse((value ?? '').trim());
                if (quantity == null || quantity < 0) {
                  return 'أدخل كمية صحيحة (صفر أو أكثر)';
                }
                return null;
              },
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
    try {
      await _inventory.update(
        item.copyWith(quantity: int.parse(controller.text.trim())),
      );
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _openForm({InventoryItem? initial}) async {
    final nameController = TextEditingController(text: initial?.name ?? '');
    final quantityController = TextEditingController(
      text: (initial?.quantity ?? 0).toString(),
    );
    final minController = TextEditingController(
      text: (initial?.minQuantity ?? 0).toString(),
    );
    final unitController = TextEditingController(text: initial?.unit ?? '');
    final notesController =
        TextEditingController(text: initial?.notes ?? '');
    var category = initial?.category ?? 'supply';
    var expiryDate = initial?.expiryDate ?? '';
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: Text(initial == null ? 'إضافة عنصر' : 'تعديل عنصر'),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'الاسم *',
                        ),
                        validator: (value) => (value ?? '').trim().isEmpty
                            ? 'أدخل اسم العنصر'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: category,
                        decoration: const InputDecoration(
                          labelText: 'الفئة',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'medicine',
                            child: Text('دواء'),
                          ),
                          DropdownMenuItem(
                            value: 'supply',
                            child: Text('مستلزم'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => category = value);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: quantityController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'الكمية *',
                              ),
                              validator: (value) {
                                final q =
                                    int.tryParse((value ?? '').trim());
                                if (q == null || q < 0) {
                                  return 'كمية صحيحة';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: minController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'حد التنبيه *',
                              ),
                              validator: (value) {
                                final q =
                                    int.tryParse((value ?? '').trim());
                                if (q == null || q < 0) {
                                  return 'كمية صحيحة';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: unitController,
                        decoration: const InputDecoration(
                          labelText: 'الوحدة (مثال: علبة، قطعة)',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.calendar_today_rounded, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              expiryDate.isEmpty
                                  ? 'تاريخ الانتهاء: غير محدد'
                                  : 'تاريخ الانتهاء: $expiryDate',
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: dialogContext,
                                initialDate: parseDate(expiryDate) ??
                                    DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2100),
                                locale: const Locale('ar'),
                              );
                              if (picked != null) {
                                setDialogState(
                                  () => expiryDate = formatDate(picked),
                                );
                              }
                            },
                            child: const Text('اختيار'),
                          ),
                          if (expiryDate.isNotEmpty)
                            TextButton(
                              onPressed: () =>
                                  setDialogState(() => expiryDate = ''),
                              child: const Text('مسح'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: notesController,
                        decoration: const InputDecoration(
                          labelText: 'ملاحظات (اختياري)',
                        ),
                        maxLines: 2,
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
      },
    );
    if (saved != true) return;
    final item = InventoryItem(
      id: initial?.id ?? '',
      name: nameController.text.trim(),
      category: category,
      quantity: int.tryParse(quantityController.text.trim()) ?? 0,
      minQuantity: int.tryParse(minController.text.trim()) ?? 0,
      unit: unitController.text.trim(),
      expiryDate: expiryDate,
      notes: notesController.text.trim(),
    );
    try {
      if (initial == null) {
        await _inventory.add(item);
        await showSuccessCheck(context, 'تمت إضافة العنصر');
      } else {
        await _inventory.update(item);
        await showSuccessCheck(context, 'تم تعديل العنصر');
      }
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _confirmDelete(InventoryItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف العنصر'),
        content: Text('هل أنت متأكد من حذف «${item.name}» من المخزون؟'),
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
      await _inventory.delete(item.id);
      await showSuccessCheck(context, 'تم حذف العنصر');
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
        label: const Text('عنصر جديد'),
      ),
      body: StreamBuilder<List<InventoryItem>>(
        stream: _inventoryStream(),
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
                          : 'تعذّر تحميل المخزون: $error',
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
          final counts = inventoryAlertCounts(all);
          final filtered = filterInventoryItems(
            all,
            query: _query,
            category: _category,
            alertsOnly: _alertsOnly,
          );
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: InkWell(
                  onTap: () =>
                      setState(() => _alertsOnly = !_alertsOnly),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _alertsOnly
                          ? Theme.of(context).colorScheme.errorContainer
                          : (counts.lowStock + counts.expired + counts.expiringSoon > 0
                              ? Colors.orange.withValues(alpha: 0.16)
                              : Theme.of(context).colorScheme.primaryContainer),
                      borderRadius: BorderRadius.circular(12),
                      border: _alertsOnly
                          ? Border.all(color: Theme.of(context).colorScheme.error, width: 2)
                          : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تنبيهات المخزون — اضغط لعرض العناصر التي تحتاج انتباهاً فقط',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'مخزون منخفض: ${counts.lowStock} • منتهي الصلاحية: ${counts.expired} • ينتهي خلال 30 يوماً: ${counts.expiringSoon}',
                        ),
                        if (_alertsOnly)
                          const Text(
                            'يتم الآن عرض عناصر التنبيه فقط — اضغط مجدداً لإلغاء التصفية',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'بحث بالاسم أو الوحدة أو الملاحظات',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final entry in const {
                      'all': 'الكل',
                      'medicine': 'أدوية',
                      'supply': 'مستلزمات',
                    }.entries)
                      ChoiceChip(
                        label: Text(entry.value),
                        selected: _category == entry.key,
                        onSelected: (_) =>
                            setState(() => _category = entry.key),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          all.isEmpty
                              ? 'المخزون فارغ — أضف أول عنصر'
                              : 'لا توجد عناصر مطابقة للبحث أو التصفية',
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 80),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final item = filtered[index];
                          final status = expiryStatus(item);
                          final isAlert = item.isLowStock ||
                              status != ExpiryStatus.ok;
                          final rowColor = status == ExpiryStatus.expired
                              ? Theme.of(context).colorScheme.errorContainer
                              : status == ExpiryStatus.expiringSoon
                                  ? Colors.orange.withValues(alpha: 0.16)
                                  : item.isLowStock
                                      ? Colors.amber.withValues(alpha: 0.16)
                                      : null;
                          return Entrance(index: index, child: Card(
                            color: rowColor,
                            margin: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: isAlert
                                    ? Theme.of(context).colorScheme.error
                                    : Theme.of(context).colorScheme.primary,
                                child: Icon(
                                  item.category == 'medicine'
                                      ? Icons.medication_rounded
                                      : Icons.inventory_2_rounded,
                                  color: Colors.white,
                                ),
                              ),
                              title: Text(
                                item.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                [
                                  inventoryCategoryLabel(item.category),
                                  'الكمية: ${item.quantity}${item.unit.isEmpty ? '' : ' ${item.unit}'}',
                                  'الحد الأدنى: ${item.minQuantity}',
                                  if (item.expiryDate.isNotEmpty)
                                    'الانتهاء: ${item.expiryDate}',
                                  if (item.isLowStock) 'مخزون منخفض',
                                  if (status == ExpiryStatus.expired)
                                    'منتهي الصلاحية',
                                  if (status == ExpiryStatus.expiringSoon)
                                    'ينتهي قريباً',
                                ].join(' • '),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.remove_rounded),
                                    tooltip: 'إنقاص',
                                    onPressed: item.quantity > 0
                                        ? () => _adjustQuantity(item, -1)
                                        : null,
                                  ),
                                  InkWell(
                                    onTap: () => _setQuantity(item),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      child: Text(
                                        '${item.quantity}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.add_rounded),
                                    tooltip: 'زيادة',
                                    onPressed: () =>
                                        _adjustQuantity(item, 1),
                                  ),
                                  PopupMenuButton<String>(
                                    onSelected: (value) {
                                      if (value == 'edit') {
                                        _openForm(initial: item);
                                      } else if (value == 'delete') {
                                        _confirmDelete(item);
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

  Stream<List<InventoryItem>> _inventoryStream() {
    try {
      return _inventory.watchAll();
    } on FirebaseUnavailableException catch (e) {
      return Stream.error(e);
    }
  }
}
