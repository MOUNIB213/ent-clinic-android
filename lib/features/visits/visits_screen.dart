import 'package:flutter/material.dart';

import '../../core/widgets/motion.dart';

import '../../core/errors/firebase_unavailable_exception.dart';
import '../../core/pdf/prescription_pdf.dart';
import '../../core/utils/date_utils.dart';
import '../../models/patient.dart';
import '../../models/visit.dart';
import '../../repositories/patients_repository.dart';
import '../../repositories/visits_repository.dart';
import 'visit_detail_screen.dart';
import 'visit_form_screen.dart';

/// Consultations list: newest first, searchable by patient name,
/// filterable by area and by date. Starts empty — no fake data.
class VisitsScreen extends StatefulWidget {
  const VisitsScreen({
    super.key,
    VisitsRepository? visitsRepository,
    PatientsRepository? patientsRepository,
  })  : _visitsRepository = visitsRepository ?? const FirestoreVisitsRepository(),
        _patientsRepository =
            patientsRepository ?? const FirestorePatientsRepository();

  final VisitsRepository _visitsRepository;
  final PatientsRepository _patientsRepository;

  @override
  State<VisitsScreen> createState() => _VisitsScreenState();
}

class _VisitsScreenState extends State<VisitsScreen> {
  List<Visit> _visits = [];
  Map<String, Patient> _patientsById = {};
  bool _loading = true;
  String? _error;

  String _searchQuery = '';
  String _areaFilter = 'all';
  String? _dateFilter;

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
      final patients = await widget._patientsRepository.getAll();
      final visits = await widget._visitsRepository.getAll();
      if (!mounted) return;
      visits.sort((a, b) => b.date.compareTo(a.date));
      setState(() {
        _patientsById = {for (final p in patients) p.id: p};
        _visits = visits;
        _loading = false;
      });
    } on FirebaseUnavailableException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذّر تحميل الاستشارات: $e';
        _loading = false;
      });
    }
  }

  List<Visit> get _filtered {
    final query = _searchQuery.trim().toLowerCase();
    return _visits.where((visit) {
      if (_areaFilter != 'all' && visit.area != _areaFilter) return false;
      if (_dateFilter != null && visit.date != _dateFilter) return false;
      if (query.isEmpty) return true;
      final patient = _patientsById[visit.patientId];
      final name = (patient?.fullName ?? '').toLowerCase();
      return name.contains(query) ||
          visit.diagnosis.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _pickDateFilter() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: parseDate(_dateFilter ?? '') ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _dateFilter = formatDate(picked));
  }

  Future<void> _openDetail(Visit visit) async {
    final patient = _patientsById[visit.patientId];
    if (patient == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر العثور على ملف هذا المريض.')),
      );
      return;
    }
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VisitDetailScreen(visit: visit, patient: patient),
      ),
    );
    if (changed == true) _load();
  }

  Future<void> _openForm({Visit? visit}) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => VisitFormScreen(visit: visit)),
    );
    if (changed == true) _load();
  }

  Future<void> _confirmDelete(Visit visit) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الاستشارة'),
        content: const Text('هل أنت متأكد من حذف هذه الاستشارة؟ لا يمكن التراجع عن هذا الإجراء.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget._visitsRepository.delete(visit.id);
      _load();
    } on FirebaseUnavailableException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذّر حذف الاستشارة: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(),
        tooltip: 'استشارة جديدة',
        child: const Icon(Icons.add_rounded),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off_rounded, size: 48),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _load,
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: TextField(
                        decoration: const InputDecoration(
                          labelText: 'بحث باسم المريض',
                          prefixIcon: Icon(Icons.search_rounded),
                        ),
                        onChanged: (value) =>
                            setState(() => _searchQuery = value),
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          _areaChip('all', 'الكل'),
                          _areaChip('ear', 'الأذن'),
                          _areaChip('nose', 'الأنف'),
                          _areaChip('throat', 'الحنجرة'),
                          _areaChip('general', 'عام'),
                          const SizedBox(width: 8),
                          ActionChip(
                            avatar: const Icon(Icons.calendar_today_rounded, size: 18),
                            label: Text(_dateFilter ?? 'التاريخ'),
                            onPressed: _pickDateFilter,
                          ),
                          if (_dateFilter != null)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: IconButton(
                                icon: const Icon(Icons.clear_rounded),
                                tooltip: 'إلغاء فلتر التاريخ',
                                onPressed: () =>
                                    setState(() => _dateFilter = null),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'لا توجد استشارات بعد.\nاضغط على زر + لإضافة أول استشارة.',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.builder(
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final visit = filtered[index];
                                  final patient =
                                      _patientsById[visit.patientId];
                                  return Entrance(index: index, child: Card(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 4,
                                    ),
                                    child: ListTile(
                                      title: Text(
                                        patient?.fullName ?? 'مريض غير معروف',
                                      ),
                                      subtitle: Text(
                                        '${visit.date} • ${visitAreaLabel(visit.area)}'
                                        '${visit.diagnosis.trim().isNotEmpty ? ' • ${visit.diagnosis}' : ''}',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      trailing: IconButton(
                                        icon: const Icon(Icons.delete_outline_rounded),
                                        tooltip: 'حذف',
                                        onPressed: () =>
                                            _confirmDelete(visit),
                                      ),
                                      onTap: () => _openDetail(visit),
                                    ),
                                  ));
                                },
                              ),
                            ),
                    ),
                  ],
                ),
    );
  }

  Widget _areaChip(String value, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: ChoiceChip(
        label: Text(label),
        selected: _areaFilter == value,
        onSelected: (_) => setState(() => _areaFilter = value),
      ),
    );
  }
}
