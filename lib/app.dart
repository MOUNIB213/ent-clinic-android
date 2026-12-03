import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/errors/startup_error.dart';
import 'core/firebase/firebase_options.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'core/widgets/clinic_app_bar.dart';
import 'core/widgets/icon_badge.dart';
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
///
/// The theme (light / dark / system) comes from [ThemeController] and is
/// persisted on-device; the user changes it from Settings → المظهر.
class EntClinicApp extends StatefulWidget {
  const EntClinicApp({super.key, this.authService, this.themeController});

  /// Injectable for tests; defaults to the real [AuthService].
  final AuthService? authService;

  /// Injectable for tests; defaults to a controller that restores the
  /// saved mode from secure storage.
  final ThemeController? themeController;

  @override
  State<EntClinicApp> createState() => _EntClinicAppState();
}

class _EntClinicAppState extends State<EntClinicApp> {
  late final AuthService _auth;
  late final ThemeController _themeController;
  bool _checkingSession = true;
  bool _loggedIn = false;

  @override
  void initState() {
    super.initState();
    _auth = widget.authService ?? AuthService();
    _themeController = widget.themeController ?? ThemeController();
    _themeController.load();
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
        return ListenableBuilder(
          listenable: _themeController,
          builder: (context, _) {
            return MaterialApp(
              title: 'عيادة الأنف والأذن والحنجرة',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: _themeController.mode,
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
                          ? HomeShell(
                              onLogout: () async {
                                await _auth.logout();
                                setState(() => _loggedIn = false);
                              },
                              themeController: _themeController,
                            )
                          : LoginScreen(onLoggedIn: _onLoggedIn),
            );
          },
        );
      },
    );
  }
}

/// Home shell: a slim [ClinicAppBar] on top (brand + current section,
/// 56px) and a modern [NavigationBar] at the bottom. The 9 clinic sections
/// are kept alive in an [IndexedStack] so lists keep their scroll position
/// when switching tabs.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.onLogout, this.themeController});

  final VoidCallback onLogout;

  /// Theme controller owned by [EntClinicApp]; passed to Settings so the
  /// user can switch light / dark / system from there.
  final ThemeController? themeController;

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
        SettingsScreen(
          onLogout: widget.onLogout,
          themeController: widget.themeController,
        ),
      ];

  @override
  Widget build(BuildContext context) {
    // Clinic header: reads the live clinic settings, so a name saved
    // in Settings appears here immediately.
    return StreamBuilder<ClinicSettings>(
      stream: _settingsStream,
      initialData: const ClinicSettings(),
      builder: (context, snapshot) {
        final settings = snapshot.data ?? const ClinicSettings();
        return Scaffold(
          appBar: ClinicAppBar(
            clinicName: settings.clinicName,
            sectionTitle: _destinations[_index].label,
            showOffline: !firebaseAvailable,
          ),
          body: IndexedStack(index: _index, children: _screens),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: _destinations
                .map(
                  (d) => NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: d.label,
                  ),
                )
                .toList(),
          ),
        );
      },
    );
  }
}

/// One bottom-navigation destination: outlined icon when idle, filled
/// rounded icon when selected. The icon mapping follows the original
/// sections (استشارات = medical_services, الخدمات = list_alt).
class _Destination {
  const _Destination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

const List<_Destination> _destinations = [
  _Destination(
    icon: Icons.dashboard_outlined,
    selectedIcon: Icons.dashboard_rounded,
    label: 'نظرة عامة',
  ),
  _Destination(
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month_rounded,
    label: 'المواعيد',
  ),
  _Destination(
    icon: Icons.people_outline_rounded,
    selectedIcon: Icons.people_rounded,
    label: 'المرضى',
  ),
  _Destination(
    icon: Icons.medical_services_outlined,
    selectedIcon: Icons.medical_services_rounded,
    label: 'الاستشارات',
  ),
  _Destination(
    icon: Icons.list_alt_outlined,
    selectedIcon: Icons.list_alt_rounded,
    label: 'الخدمات',
  ),
  _Destination(
    icon: Icons.payments_outlined,
    selectedIcon: Icons.payments_rounded,
    label: 'المدفوعات',
  ),
  _Destination(
    icon: Icons.inventory_2_outlined,
    selectedIcon: Icons.inventory_2_rounded,
    label: 'المخزون',
  ),
  _Destination(
    icon: Icons.bar_chart_outlined,
    selectedIcon: Icons.bar_chart_rounded,
    label: 'التقارير',
  ),
  _Destination(
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings_rounded,
    label: 'الإعدادات',
  ),
];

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
              Center(
                child: IconBadge(
                  icon: Icons.error_outline_rounded,
                  size: 72,
                  iconSize: 36,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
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
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                  borderRadius: BorderRadius.circular(16),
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
