import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/errors/firebase_unavailable_exception.dart';
import '../../core/widgets/clinic_logo.dart';
import '../../repositories/settings_repository.dart';
import 'auth_service.dart';
import 'telegram_login_service.dart';

/// Login screen with the three login methods the clinic supports.
///
/// * Admin (always): first run shows setup (username + password + confirm,
///   stored as a SHA-256 hash); afterwards username + password login.
/// * Email (always): Firebase email/password sign-in. Accounts are created
///   in the Firebase console only — there is no self-signup UI here.
/// * Telegram (only when a bot username + token are saved in Settings):
///   deep-link one-time-code flow, see [TelegramLoginService]. The
///   telegram.org Login Widget is NOT used: it only renders on a domain
///   registered in BotFather, which a Flutter app has no way to satisfy.
///
/// Every successful login creates a 30-day local session (tagged with its
/// method) and calls [onLoggedIn]; the app shell then shows the home shell.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onLoggedIn,
    this.authService,
    this.settingsRepository,
    this.telegramService,
  });

  final VoidCallback onLoggedIn;

  /// Injectable for tests; defaults to the real services.
  final AuthService? authService;
  final SettingsRepository? settingsRepository;
  final TelegramLoginService? telegramService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final AuthService _auth;
  late final TelegramLoginService _telegram;

  final _adminUsernameController = TextEditingController();
  final _adminPasswordController = TextEditingController();
  final _adminConfirmController = TextEditingController();
  final _emailController = TextEditingController();
  final _emailPasswordController = TextEditingController();

  bool _loading = true;
  bool _isFirstRun = false;
  bool _adminBusy = false;
  bool _emailBusy = false;
  String? _adminError;
  String? _emailError;
  String? _telegramError;

  // Telegram state: shown only when a bot is configured in Settings.
  String _botUsername = '';
  String _botToken = '';
  bool get _telegramConfigured =>
      _botUsername.isNotEmpty && _botToken.isNotEmpty;
  bool _waitingTelegram = false;
  bool _telegramCancelled = false;
  String _telegramCode = '';

  @override
  void initState() {
    super.initState();
    _auth = widget.authService ?? AuthService();
    _telegram = widget.telegramService ?? TelegramLoginService();
    _init();
  }

  Future<void> _init() async {
    final isFirstRun = await _auth.needsAdminSetup;
    String botUsername = '';
    String botToken = '';
    try {
      final settings = await (widget.settingsRepository ??
              FirestoreSettingsRepository())
          .get();
      botUsername = settings.telegramBotUsername.trim();
      // The username must be a valid Telegram bot name (Latin letters,
      // ending in 'bot'); anything else cannot open a bot chat.
      if (botUsername.startsWith('@')) {
        botUsername = botUsername.substring(1);
      }
      botToken = settings.telegramBotToken.trim();
    } on FirebaseUnavailableException {
      // Firebase/settings unavailable: Telegram login stays hidden; admin
      // and email login still work (email shows the Firebase error itself).
      botUsername = '';
      botToken = '';
    } catch (_) {
      botUsername = '';
      botToken = '';
    }
    if (!mounted) return;
    setState(() {
      _isFirstRun = isFirstRun;
      _botUsername = botUsername;
      _botToken = botToken;
      _loading = false;
    });
  }

  Future<void> _submitAdmin() async {
    final username = _adminUsernameController.text.trim();
    final password = _adminPasswordController.text;
    if (username.isEmpty) {
      setState(() => _adminError = 'أدخل اسم المستخدم.');
      return;
    }
    if (password.length < 4) {
      setState(
        () => _adminError = 'كلمة المرور قصيرة جداً (4 أحرف على الأقل).',
      );
      return;
    }
    if (_isFirstRun) {
      if (password != _adminConfirmController.text) {
        setState(() => _adminError = 'كلمتا المرور غير متطابقتين.');
        return;
      }
    }
    setState(() {
      _adminBusy = true;
      _adminError = null;
    });
    try {
      if (_isFirstRun) {
        await _auth.setupAdmin(username: username, password: password);
      } else {
        final ok = await _auth.loginAdmin(
          username: username,
          password: password,
        );
        if (!ok) {
          setState(
            () => _adminError = 'اسم المستخدم أو كلمة المرور غير صحيحة.',
          );
          return;
        }
      }
      widget.onLoggedIn();
    } finally {
      if (mounted) setState(() => _adminBusy = false);
    }
  }

  Future<void> _submitEmail() async {
    final email = _emailController.text.trim();
    final password = _emailPasswordController.text;
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _emailError = 'أدخل بريداً إلكترونياً صالحاً.');
      return;
    }
    if (password.isEmpty) {
      setState(() => _emailError = 'أدخل كلمة السر.');
      return;
    }
    setState(() {
      _emailBusy = true;
      _emailError = null;
    });
    try {
      await _auth.loginWithEmail(email: email, password: password);
      widget.onLoggedIn();
    } on FirebaseUnavailableException catch (e) {
      setState(() => _emailError = e.message);
    } on FirebaseLoginException catch (e) {
      setState(() => _emailError = e.message);
    } finally {
      if (mounted) setState(() => _emailBusy = false);
    }
  }

  Future<void> _startTelegramLogin() async {
    final code = TelegramLoginService.generateLoginCode();
    await _telegram.storeCode(code);
    final link = TelegramLoginService.buildDeepLink(_botUsername, code);
    setState(() {
      _telegramCode = code;
      _telegramError = null;
      _waitingTelegram = true;
      _telegramCancelled = false;
    });
    // Opens the bot chat in Telegram (external app). If Telegram is not
    // installed the system shows the link handling options.
    await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    final match = await _telegram.pollForLogin(
      botToken: _botToken,
      code: code,
      shouldStop: () => _telegramCancelled,
    );
    await _telegram.clearStoredCode();
    if (!mounted) return;
    if (match != null) {
      await _auth.loginWithTelegram(match);
      widget.onLoggedIn();
      return;
    }
    setState(() {
      _waitingTelegram = false;
      if (!_telegramCancelled) {
        _telegramError =
            'انتهت المهلة دون تأكيد الدخول. تأكد من الضغط على «ابدأ» في البوت ثم حاول مجدداً.';
      }
    });
  }

  void _cancelTelegramLogin() {
    setState(() {
      _telegramCancelled = true;
      _waitingTelegram = false;
      _telegramError = null;
    });
  }

  @override
  void dispose() {
    _adminUsernameController.dispose();
    _adminPasswordController.dispose();
    _adminConfirmController.dispose();
    _emailController.dispose();
    _emailPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              const Center(child: ClinicLogo(size: 110)),
              const SizedBox(height: 16),
              Text(
                'عيادة الأنف والأذن والحنجرة',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                _isFirstRun
                    ? 'إعداد أول مرة: اختر اسم مستخدم وكلمة مرور للمسؤول'
                    : 'تسجيل الدخول',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 32),
              _sectionTitle('دخول المسؤول'),
              const SizedBox(height: 12),
              TextField(
                controller: _adminUsernameController,
                decoration: const InputDecoration(
                  labelText: 'اسم المستخدم',
                  prefixIcon: Icon(Icons.person_rounded),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _adminPasswordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'كلمة المرور',
                  prefixIcon: Icon(Icons.lock_rounded),
                ),
                textInputAction:
                    _isFirstRun ? TextInputAction.next : TextInputAction.done,
                onSubmitted: (_) => _submitAdmin(),
              ),
              if (_isFirstRun) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _adminConfirmController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'تأكيد كلمة المرور',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                  onSubmitted: (_) => _submitAdmin(),
                ),
              ],
              if (_adminError != null) ...[
                const SizedBox(height: 12),
                _errorText(_adminError!),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _adminBusy ? null : _submitAdmin,
                child: Text(
                  _adminBusy
                      ? 'جارٍ التحقق…'
                      : _isFirstRun
                          ? 'حفظ كلمة المرور'
                          : 'دخول',
                ),
              ),
              const SizedBox(height: 32),
              _divider('أو'),
              const SizedBox(height: 24),
              _sectionTitle('الدخول بالبريد الإلكتروني'),
              const SizedBox(height: 4),
              Text(
                'الحسابات تُنشأ من لوحة تحكم Firebase فقط (Authentication ← Add user).',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'البريد الإلكتروني',
                  prefixIcon: Icon(Icons.email_rounded),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _emailPasswordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'كلمة السر',
                  prefixIcon: Icon(Icons.lock_rounded),
                ),
                onSubmitted: (_) => _submitEmail(),
              ),
              if (_emailError != null) ...[
                const SizedBox(height: 12),
                _errorText(_emailError!),
              ],
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _emailBusy ? null : _submitEmail,
                child: Text(
                  _emailBusy ? 'جارٍ تسجيل الدخول…' : 'الدخول بالبريد الإلكتروني',
                ),
              ),
              if (_telegramConfigured) ...[
                const SizedBox(height: 32),
                _divider('أو'),
                const SizedBox(height: 24),
                _sectionTitle('الدخول عبر تلغرام'),
                const SizedBox(height: 4),
                Text(
                  'يُفتح البوت في تلغرام، اضغط «ابدأ» وسيتم دخولك تلقائياً.\n'
                  'ملاحظة: رمز البوت (token) محفوظ على هذا الجهاز، وهو ضروري '
                  'للتحقق من رسالة البدء عبر Telegram.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                if (_waitingTelegram) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(height: 12),
                          const Text(
                            'افتح البوت واضغط ابدأ…',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'الرمز: $_telegramCode',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: _cancelTelegramLogin,
                            child: const Text('إلغاء'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else ...[
                  OutlinedButton.icon(
                    onPressed: _startTelegramLogin,
                    icon: const Icon(Icons.send_rounded),
                    label: const Text('الدخول عبر تلغرام'),
                  ),
                ],
                if (_telegramError != null) ...[
                  const SizedBox(height: 12),
                  _errorText(_telegramError!),
                ],
              ],
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: Theme.of(context)
          .textTheme
          .titleMedium
          ?.copyWith(fontWeight: FontWeight.bold),
    );
  }

  Widget _divider(String label) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(label),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }

  Widget _errorText(String message) {
    return Text(
      message,
      textAlign: TextAlign.center,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    );
  }
}
