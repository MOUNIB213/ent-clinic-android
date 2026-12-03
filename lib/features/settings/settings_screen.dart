import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/backup/backup_service.dart';
import '../../core/errors/firebase_unavailable_exception.dart';
import '../../core/firebase/firebase_options.dart';
import '../../core/services/session_service.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/error_ui.dart';
import '../../models/backup.dart';
import '../../models/clinic_settings.dart';
import '../../repositories/repositories.dart';

/// Settings screen: clinic info, Telegram bot, backup/restore, Firebase
/// info, admin credentials and app info.
///
/// The admin token is never displayed back: only «محفوظ» / «غير محفوظ»
/// is shown, and the token field starts empty — typing a new token
/// replaces it, leaving it empty keeps the stored one.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.onLogout, this.themeController});

  /// Called after logout (or after a password change) so the app shell can
  /// return to the login screen.
  final VoidCallback? onLogout;

  /// Theme controller owned by the app shell. When null (e.g. in tests)
  /// the appearance section is hidden.
  final ThemeController? themeController;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _settingsRepo = FirestoreSettingsRepository();
  final _sessions = SessionService();

  late final BackupService _backup = BackupService(
    patients: FirestorePatientsRepository(),
    services: FirestoreServicesRepository(),
    appointments: FirestoreAppointmentsRepository(),
    visits: FirestoreVisitsRepository(),
    payments: FirestorePaymentsRepository(),
    inventory: FirestoreInventoryRepository(),
    attachments: FirestoreAttachmentsRepository(),
    settings: _settingsRepo,
  );

  ClinicSettings? _settings;
  bool _loading = true;
  bool _saving = false;
  bool _busyBackup = false;
  String? _error;
  String _adminUsername = 'المسؤول';

  final _clinicName = TextEditingController();
  final _doctorName = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _workStart = TextEditingController();
  final _workEnd = TextEditingController();
  final _currency = TextEditingController();
  final _botUsername = TextEditingController();
  final _botToken = TextEditingController();

  final _currentPassword = TextEditingController();
  final _newUsername = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();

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
      final settings = await _settingsRepo.get();
      final username = await _sessions.adminUsername;
      setState(() {
        _settings = settings;
        _adminUsername = username;
        _clinicName.text = settings.clinicName;
        _doctorName.text = settings.doctorName;
        _phone.text = settings.phone;
        _address.text = settings.address;
        _workStart.text = settings.workStart;
        _workEnd.text = settings.workEnd;
        _currency.text = settings.currency;
        _botUsername.text = settings.telegramBotUsername;
        _botToken.text = '';
        _newUsername.text = username;
        _loading = false;
      });
    } on FirebaseUnavailableException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'تعذّر تحميل الإعدادات: $e';
        _loading = false;
      });
    }
  }

  ClinicSettings _editedSettings() {
    final current = _settings ?? const ClinicSettings();
    return current.copyWith(
      clinicName: _clinicName.text.trim(),
      doctorName: _doctorName.text.trim(),
      phone: _phone.text.trim(),
      address: _address.text.trim(),
      workStart: _workStart.text.trim(),
      workEnd: _workEnd.text.trim(),
      currency: _currency.text.trim().isEmpty ? 'د.ج' : _currency.text.trim(),
      telegramBotUsername: _botUsername.text.trim(),
      // A new token only when the user typed one; an empty field keeps the
      // stored token (which is never shown back).
      telegramBotToken: _botToken.text.isEmpty
          ? current.telegramBotToken
          : _botToken.text.trim(),
    );
  }

  Future<void> _saveSettings() async {
    setState(() => _saving = true);
    try {
      final updated = _editedSettings();
      await _settingsRepo.save(updated);
      setState(() {
        _settings = updated;
        _botToken.text = '';
      });
      if (mounted) {
        await showSuccessCheck(context, 'تم حفظ الإعدادات.');
      }
    } on FirebaseUnavailableException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError('تعذّر حفظ الإعدادات: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // ---- Backup / restore -------------------------------------------------

  Future<void> _exportBackup() async {
    setState(() => _busyBackup = true);
    try {
      final json = await _backup.exportJson();
      final dir = await getTemporaryDirectory();
      final fileName = 'ent-clinic-backup-${todayString()}.json';
      final file = File('${dir.path}/$fileName');
      await file.writeAsString(json, flush: true);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)]),
      );
      if (mounted) {
        await showSuccessCheck(context, 'تم إنشاء النسخة الاحتياطية.');
      }
    } on FirebaseUnavailableException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError('تعذّر إنشاء النسخة الاحتياطية: $e');
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }

  Future<void> _importBackup() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked == null || picked.files.isEmpty) return;
    final file = picked.files.single;
    String? text;
    if (file.bytes != null) {
      text = utf8.decode(file.bytes!);
    } else if (file.path != null) {
      text = await File(file.path!).readAsString();
    }
    if (text == null) {
      _showError('تعذّرت قراءة الملف المختار.');
      return;
    }
    late final ClinicBackup backup;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) {
        throw BackupValidationException(
          'ملف النسخة الاحتياطية غير صالح: يجب أن يكون كائن JSON.',
        );
      }
      backup = BackupService.validateAndParse(decoded);
    } on BackupValidationException catch (e) {
      _showError(e.message);
      return;
    } catch (e) {
      _showError('تعذّرت قراءة ملف النسخة الاحتياطية: $e');
      return;
    }
    if (!mounted) return;
    // Step 1: show what the backup contains.
    final proceed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('استعادة نسخة احتياطية'),
        content: Text(
          'تحتوي النسخة على:\n'
          '• ${backup.patients.length} مريض\n'
          '• ${backup.appointments.length} موعد\n'
          '• ${backup.visits.length} استشارة\n'
          '• ${backup.payments.length} دفعة\n'
          '• ${backup.services.length} خدمة\n'
          '• ${backup.inventory.length} عنصر مخزون\n'
          '• ${backup.attachments.length} مرفق',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('متابعة'),
          ),
        ],
      ),
    );
    if (proceed != true || !mounted) return;
    // Step 2: explicit wipe warning — nothing is restored before this.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تحذير: سيتم مسح البيانات الحالية'),
        content: const Text(
          'ستقوم الاستعادة بمسح جميع بيانات العيادة الحالية نهائياً '
          '(المرضى، المواعيد، الاستشارات، المدفوعات، المخزون والمرفقات) '
          'واستبدالها بمحتوى النسخة الاحتياطية. لا يمكن التراجع عن هذا الإجراء.\n\n'
          'ملاحظة: ملفات المرفقات نفسها تبقى في Firebase Storage؛ '
          'تُستعاد بياناتها (الاسم والمسار والرابط) فقط.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('نعم، امسح واستعد الآن'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busyBackup = true);
    try {
      await _backup.restore(backup);
      await _load();
      await showSuccessCheck(context, 'تمت الاستعادة بنجاح.');
    } on FirebaseUnavailableException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError('فشلت الاستعادة: $e');
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }

  // ---- Admin credentials -------------------------------------------------

  Future<void> _changeAdminCredentials() async {
    final current = _currentPassword.text;
    final newPassword = _newPassword.text;
    final newUsername = _newUsername.text.trim();
    if (current.isEmpty || newPassword.isEmpty) {
      _showError('أدخل كلمة المرور الحالية والجديدة.');
      return;
    }
    if (newPassword.length < 4) {
      _showError('كلمة المرور الجديدة قصيرة جداً (4 أحرف على الأقل).');
      return;
    }
    if (newPassword != _confirmPassword.text) {
      _showError('كلمتا المرور الجديدتان غير متطابقتين.');
      return;
    }
    final ok = await _sessions.verifyAdminPassword(current);
    if (!ok) {
      _showError('كلمة المرور الحالية غير صحيحة.');
      return;
    }
    await _sessions.setAdminPassword(newPassword);
    if (newUsername.isNotEmpty) {
      await _sessions.setAdminUsername(newUsername);
    }
    // End this session: the user must sign in again with the new password.
    await _sessions.clearSession();
    await showSuccessCheck(
      context,
      'تم تغيير بيانات المسؤول. سجّل الدخول مجدداً.',
    );
    widget.onLogout?.call();
  }

  Future<void> _logout() async {
    await _sessions.clearSession();
    widget.onLogout?.call();
  }

  @override
  void dispose() {
    _clinicName.dispose();
    _doctorName.dispose();
    _phone.dispose();
    _address.dispose();
    _workStart.dispose();
    _workEnd.dispose();
    _currency.dispose();
    _botUsername.dispose();
    _botToken.dispose();
    _currentPassword.dispose();
    _newUsername.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _load,
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (widget.themeController != null)
                      _SectionCard(
                        title: 'المظهر',
                        children: [
                          SegmentedButton<ThemeMode>(
                            segments: const [
                              ButtonSegment(
                                value: ThemeMode.light,
                                icon: Icon(Icons.light_mode_rounded),
                                label: Text('فاتح'),
                              ),
                              ButtonSegment(
                                value: ThemeMode.dark,
                                icon: Icon(Icons.dark_mode_rounded),
                                label: Text('داكن'),
                              ),
                              ButtonSegment(
                                value: ThemeMode.system,
                                icon: Icon(Icons.devices_rounded),
                                label: Text('تلقائي'),
                              ),
                            ],
                            selected: {widget.themeController!.mode},
                            onSelectionChanged: (modes) {
                              widget.themeController!.setMode(modes.first);
                            },
                          ),
                          const SizedBox(height: 8),
                          Text(
                            switch (widget.themeController!.mode) {
                              ThemeMode.dark =>
                                'الوضع الداكن: ألوان دافئة هادئة على طراز Claude Code.',
                              ThemeMode.light =>
                                'الوضع الفاتح: أزرق وأبيض.',
                              ThemeMode.system =>
                                'يتبع إعداد مظهر النظام في الهاتف.',
                            },
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    _SectionCard(
                      title: 'بيانات العيادة',
                      children: [
                        TextField(
                          controller: _clinicName,
                          decoration: const InputDecoration(
                            labelText: 'اسم العيادة',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _doctorName,
                          decoration: const InputDecoration(
                            labelText: 'اسم الطبيب',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'هاتف العيادة',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _address,
                          decoration: const InputDecoration(
                            labelText: 'العنوان',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _workStart,
                                decoration: const InputDecoration(
                                  labelText: 'بداية العمل (مثال 08:00)',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _workEnd,
                                decoration: const InputDecoration(
                                  labelText: 'نهاية العمل (مثال 17:00)',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _currency,
                          decoration: const InputDecoration(
                            labelText: 'العملة (مثال د.ج)',
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _saving ? null : _saveSettings,
                            child: Text(
                              _saving ? 'جارٍ الحفظ…' : 'حفظ بيانات العيادة',
                            ),
                          ),
                        ),
                      ],
                    ),
                    _SectionCard(
                      title: 'بوت تلغرام',
                      children: [
                        const Text(
                          'أنشئ البوت من @BotFather في تلغرام، ثم أدخل اسمه '
                          'والتوكن هنا. التوكن مخزّن على هذا الجهاز ويُستخدم '
                          'لتسجيل الدخول عبر تلغرام ومشاركة الوصفات.',
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _botUsername,
                          decoration: const InputDecoration(
                            labelText: 'اسم البوت (مثال mounibschoolebot)',
                            prefixText: '@',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _botToken,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: 'توكن البوت',
                            hintText: 'اتركه فارغاً للاحتفاظ بالتوكن الحالي',
                            suffixIcon: Chip(
                              label: Text(
                                (_settings?.telegramBotToken.isNotEmpty ?? false)
                                    ? 'محفوظ'
                                    : 'غير محفوظ',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _saving ? null : _saveSettings,
                            child: const Text('حفظ إعدادات تلغرام'),
                          ),
                        ),
                      ],
                    ),
                    _SectionCard(
                      title: 'النسخ الاحتياطي والاستعادة',
                      children: [
                        const Text(
                          'تصدير نسخة JSON كاملة من بيانات العيادة بنفس '
                          'صيغة لوحة التحكم على الويب، فيمكن استيرادها هناك '
                          'والعكس. ملفات المرفقات نفسها لا تُضمَّن في النسخة؛ '
                          'تُصدَّر بياناتها (الاسم والمسار والرابط) فقط، '
                          'وتبقى الملفات في Firebase Storage.',
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _busyBackup ? null : _exportBackup,
                            icon: const Icon(Icons.backup_rounded),
                            label: const Text('تصدير نسخة احتياطية'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _busyBackup ? null : _importBackup,
                            icon: const Icon(Icons.restore_rounded),
                            label: const Text('استعادة نسخة احتياطية'),
                          ),
                        ),
                      ],
                    ),
                    _SectionCard(
                      title: 'Firebase',
                      children: [
                        _InfoRow('المشروع', 'ent-clinic-e2068'),
                        _InfoRow('التطبيق', 'ent-clinic-android'),
                        _InfoRow('الحزمة', 'com.ent.clinic'),
                        _InfoRow('منطقة Firestore', 'nam5'),
                        _InfoRow(
                          'طرق تسجيل الدخول',
                          'البريد الإلكتروني / كلمة المرور',
                        ),
                        _InfoRow(
                          'حالة Firebase',
                          FirebaseAvailability.instance.available
                              ? 'متاح'
                              : 'غير متاح حالياً',
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'البيانات تُزامَن عند توفر الاتصال؛ عند انقطاعه '
                          'يعمل التطبيق على النسخة المحلية وتُزامَن '
                          'التغييرات عند عودة الاتصال.',
                          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                    _SectionCard(
                      title: 'بيانات المسؤول',
                      children: [
                        Text(
                          'المستخدم الحالي: $_adminUsername',
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _currentPassword,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'كلمة المرور الحالية',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _newUsername,
                          decoration: const InputDecoration(
                            labelText: 'اسم المستخدم الجديد',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _newPassword,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'كلمة المرور الجديدة',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _confirmPassword,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'تأكيد كلمة المرور الجديدة',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'بعد تغيير كلمة المرور سيُطلب منك تسجيل الدخول '
                          'مجدداً. الجلسات على الأجهزة الأخرى تبقى سارية '
                          'حتى انتهائها (30 يوماً) لأن الجلسات محفوظة محلياً.',
                          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _changeAdminCredentials,
                            child: const Text('تغيير بيانات المسؤول'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _logout,
                            icon: const Icon(Icons.logout_rounded),
                            label: const Text('تسجيل الخروج'),
                          ),
                        ),
                      ],
                    ),
                    _SectionCard(
                      title: 'حول التطبيق',
                      children: [
                        const _InfoRow('الإصدار', '1.1.0+6'),
                        SizedBox(height: 8),
                        Text(
                          'تطبيق إدارة عيادة الأنف والأذن والحنجرة — مواعيد، '
                          'مرضى، استشارات، مدفوعات، مخزون وتقارير.',
                        ),
                        SizedBox(height: 8),
                        Text(
                          'ملاحظة: نسخة APK هذه موقّعة بمفتاح تجريبي '
                          '(debug-signed) ولم تُختبَر على جهاز حقيقي بعد.',
                          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ],
                ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
