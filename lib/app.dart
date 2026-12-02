import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/errors/startup_error.dart';
import 'core/firebase/firebase_options.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/clinic_logo.dart';
import 'features/appointments/appointments_screen.dart';
import 'features/auth/auth_service.dart';
import 'features/auth/login_screen.dart';
import 'features/inventory/inventory_screen.dart';
import 'features/overview/overview_screen.dart';
import 'features/patients/patients_screen.dart';
import 'features/payments/payments_screen.dart';
import 'features/reports/reports_screen.dart';
import 'features/services/services_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/visits/visits_screen.dart';
import 'models/clinic_settings.dart';
import 'repositories/settings_repository.dart';

/// Root widget: Arabic RTL MaterialApp with an auth gate.
///
/// Shows [LoginScreen] until [AuthService] reports a valid 30-day session
/// (admin, Firebase email, or Telegram login), then the home shell with
/// bottom navigation across the 9 clinic sections. Logout (via
/// [AuthService.logout]) ends the local session and signs out of Firebase.
class EntClinicApp extends StatefulWidget {
  const EntClinicApp({super.key, this.authService});

  /// Injectable for tests; defaults to the real [AuthService].
  final AuthService? authService;

  @override
  State<EntClinicApp> createState() => _EntClinicAppState();
}

class _EntClinicAppState extends State<EntClinicApp> {
  late final AuthService _auth;
  bool _checkingSession = true;
  bool _loggedIn = false;

  @override
  void initState() {
    super.initState();
    _auth = widget.authService ?? AuthService();
    _checkSession();
  }

  Future<void> _checkSession() async {
    bool valid = false;
    try {
      valid = await _auth.hasValidSession;
    } catch (_) {
      // A storage failure (e.g. secure storage throwing on this device)
      // must never leave the app stuck on the loading spinner: treat it
      // as "no session" and show the login screen.
      valid = false;
    }
    if (!mounted) return;
    setState(() {
      _loggedIn = valid;
      _checkingSession = false;
    });
  }

  void _onLoggedIn() {
    setState(() => _loggedIn = true);
  }

  @override
  Widget build(BuildContext context) {
    // If a fatal startup error was captured (see startup_error.dart),
    // replace the whole UI with a readable error screen instead of a
    // black screen or a stuck spinner.
    return ValueListenableBuilder<Object?>(
      valueListenable: startupError,
      builder: (context, error, _) {
        return MaterialApp(
          title: 'عيادة الأنف والأذن والحنجرة',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) {
            // Arabic RTL first, regardless of device locale.
            return Directionality(
              textDirection: TextDirection.rtl,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: error != null
              ? StartupErrorScreen(error: error)
              : _checkingSession
                  ? const Scaffold(
                      body: Center(child: CircularProgressIndicator()))
                  : _loggedIn
                      ? HomeShell(onLogout: () async {
                          await _auth.logout();
                          setState(() => _loggedIn = false);
                        })
                      : LoginScreen(onLoggedIn: _onLoggedIn),
        );
      },
    );
  }
}

/// Home shell: bottom navigation with the 9 clinic sections.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  /// Settings stream for the header. Falls back to the default settings
  /// when Firebase is unavailable (the stream then never updates, and the
  /// header simply keeps showing the defaults).
  late final Stream<ClinicSettings> _settingsStream;

  @override
  void initState() {
    super.initState();
    try {
      _settingsStream = FirestoreSettingsRepository().watch();
    } catch (_) {
      _settingsStream = Stream.value(const ClinicSettings());
    }
  }

  List<Widget> get _screens => [
        const OverviewScreen(),
        const AppointmentsScreen(),
        const PatientsScreen(),
        const VisitsScreen(),
        const ServicesScreen(),
        const PaymentsScreen(),
        const InventoryScreen(),
        const ReportsScreen(),
        SettingsScreen(onLogout: widget.onLogout),
      ];

  static const List<BottomNavigationBarItem> _items = [
    BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'نظرة عامة'),
    BottomNavigationBarItem(icon: Icon(Icons.calendar_month), label: 'المواعيد'),
    BottomNavigationBarItem(icon: Icon(Icons.people), label: 'المرضى'),
    BottomNavigationBarItem(icon: Icon(Icons.medical_services), label: 'الاستشارات'),
    BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: 'الخدمات'),
    BottomNavigationBarItem(icon: Icon(Icons.payments), label: 'المدفوعات'),
    BottomNavigationBarItem(icon: Icon(Icons.inventory_2), label: 'المخزون'),
    BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: 'التقارير'),
    BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'الإعدادات'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          // Clinic header: reads the live clinic settings, so a name saved
          // in Settings appears here immediately.
          StreamBuilder<ClinicSettings>(
            stream: _settingsStream,
            initialData: const ClinicSettings(),
            builder: (context, snapshot) {
              final settings = snapshot.data ?? const ClinicSettings();
              return Container(
                width: double.infinity,
                color: AppTheme.primaryBlue,
                padding: const EdgeInsets.fromLTRB(16, 40, 16, 12),
                child: Row(
                  children: [
                    const ClinicLogo(size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            settings.clinicName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (settings.doctorName.isNotEmpty)
                            Text(
                              settings.doctorName,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!firebaseAvailable)
                      const Tooltip(
                        message: 'Firebase غير متاح — تُعرض البيانات المحلية',
                        child: Icon(
                          Icons.cloud_off,
                          color: Colors.white70,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          Expanded(
            child: IndexedStack(index: _index, children: _screens),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        items: _items,
      ),
    );
  }
}

/// Exposes the Firebase availability flag to the UI layer (e.g. to show a
/// banner when Firebase is unavailable). Re-exported here for convenience.
bool get isFirebaseAvailable => firebaseAvailable;

/// Shown when a fatal startup error was captured (see [startupError]).
/// Shows a readable Arabic message plus the raw error text so the problem
/// can be reported to the developer instead of the app dying silently.
class StartupErrorScreen extends StatelessWidget {
  const StartupErrorScreen({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              const Text(
                'تعذّر تشغيل التطبيق',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'حدث خطأ أثناء بدء التشغيل. أعد تشغيل التطبيق، وإذا استمرت '
                'المشكلة أرسل نص الخطأ أدناه إلى المطوّر.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(
                  error.toString(),
                  style:
                      const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  textDirection: TextDirection.ltr,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
