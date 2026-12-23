import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/diagnostics/diag_log.dart';
import 'core/l10n/l10n.dart';
import 'core/routing/app_scope.dart';
import 'core/routing/routes.dart';
import 'core/theme/app_theme.dart';
import 'features/dashboard/presentation/dashboard_screen.dart';
import 'features/diagnostics/diagnostics_screen.dart';
import 'features/driver_monitoring/presentation/monitoring_screen.dart';
import 'features/driving_detection/presentation/drive_prompt_card.dart';
import 'features/drowsiness/domain/drowsiness_engine.dart';
import 'features/drowsiness/presentation/alert_screens.dart';
import 'features/emergency/domain/emergency_models.dart';
import 'features/emergency/domain/emergency_workflow.dart';
import 'features/emergency/presentation/emergency_screens.dart';
import 'features/profile/presentation/profile_screens.dart';
import 'core/services/permission_service.dart';
import 'features/settings/presentation/permissions_screen.dart';
import 'features/settings/presentation/settings_pages.dart';
import 'features/settings/presentation/settings_screen.dart';
import 'features/trips/presentation/trip_screens.dart';

class SafeDriveApp extends StatefulWidget {
  const SafeDriveApp({super.key});

  @override
  State<SafeDriveApp> createState() => _SafeDriveAppState();
}

class _SafeDriveAppState extends State<SafeDriveApp> with WidgetsBindingObserver {
  Brightness? _applied;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => setState(() {});

  /// AppColors are read during build, so when the palette flips every element
  /// is marked dirty (navigation stack and state are kept).
  void _rebuildAll() {
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    (context as Element).visitChildren(mark);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.scope.app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final platform = WidgetsBinding.instance.platformDispatcher.platformBrightness;
        final variant = app.settings.theme.resolve(platform);
        final b = variant == AppThemeVariant.light ? Brightness.light : Brightness.dark;
        AppColors.brightness = b;
        if (_applied != null && _applied != b) WidgetsBinding.instance.addPostFrameCallback((_) => _rebuildAll());
        _applied = b;
        return MaterialApp(
          title: 'SafeDrive AI',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(variant),
          locale: Locale(app.settings.locale),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          onGenerateRoute: _route,
          initialRoute: Routes.home,
          builder: (context, child) => AlertHost(child: child!),
        );
      },
    );
  }

  static Route<dynamic> _route(RouteSettings s) {
    Widget page;
    switch (s.name) {
      case Routes.home:
        page = const HomeShell();
      case Routes.monitoring:
        page = const MonitoringScreen();
      case Routes.trips:
        page = const TripHistoryScreen();
      case Routes.tripDetails:
        final id = s.arguments;
        page = id is int ? TripDetailsScreen(tripId: id) : const TripHistoryScreen();
      case Routes.settings:
        page = const SettingsScreen();
      case Routes.contacts:
        page = const ContactsScreen();
      case Routes.emergencySettings:
        page = const EmergencySettingsScreen();
      case Routes.alertSettings:
        page = const AlertSettingsScreen();
      case Routes.cameraSettings:
        page = const CameraSettingsScreen();
      case Routes.privacy:
        page = const PrivacyScreen();
      case Routes.general:
        page = const GeneralSettingsScreen();
      case Routes.about:
        page = const AboutScreen();
      case Routes.diagnostics when kDiagnosticsBuild:
        page = const DiagnosticsScreen();
      default:
        page = const HomeShell();
    }
    return MaterialPageRoute(builder: (_) => page, settings: s);
  }
}

/// Presents safety-critical overlays above every route, driven purely by
/// the emergency workflow and drowsiness engine state.
/// Priority: emergency > critical drowsiness > early warning.
class AlertHost extends StatelessWidget {
  const AlertHost({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sc = context.scope;
    return ListenableBuilder(
      listenable: Listenable.merge([sc.session, sc.emergency]),
      builder: (context, _) {
        final em = sc.emergency;
        final alert = sc.session.alertState.activeAlert;
        Widget? overlay;
        String key = 'none';
        if (em.phase != EmergencyPhase.idle) {
          final crashCountdown = em.phase == EmergencyPhase.countdown && em.trigger == EmergencyTrigger.crash;
          overlay = crashCountdown ? const CrashScreen() : const SosScreen();
          key = crashCountdown ? 'crash' : 'sos';
        } else if (alert == DrowsinessLevel.critical) {
          overlay = const CriticalAlertScreen();
          key = 'critical';
        } else if (alert == DrowsinessLevel.early) {
          overlay = const EarlyWarningScreen();
          key = 'early';
        }
        uiAlertTrace.report(key);
        // "Turn on tracking?" only when nothing safety-critical is showing.
        final showPrompt = overlay == null && sc.session.drivePromptPending && !sc.session.isMonitoring;
        return Stack(
          children: [
            child,
            if (showPrompt) const DrivePromptCard(),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: overlay == null
                  ? const SizedBox.shrink(key: ValueKey('none'))
                  : KeyedSubtree(
                      key: ValueKey(key),
                      child: HeroControllerScope.none(
                        child: Navigator(onGenerateRoute: (_) => PageRouteBuilder(pageBuilder: (_, _, _) => overlay!)),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  /// Injectable for tests.
  @visibleForTesting
  static PermissionService? permissions;

  /// Tests: allow the launch check to run again.
  @visibleForTesting
  static void resetLaunchCheck() => _HomeShellState._permsChecked = false;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  /// Once per app launch: list any permission that is off.
  static bool _permsChecked = false;

  void _checkPermissionsOnce() {
    if (_permsChecked) return;
    _permsChecked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) MissingPermissionsDialog.showIfNeeded(context, HomeShell.permissions ?? PermissionService());
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.scope.app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        if (app.needsOnboarding) return const OnboardingScreen();
        // First launch: the list of permissions, once.
        if (app.needsPermissionsIntro) return const PermissionsIntroScreen();
        _checkPermissionsOnce();
        return _shell(context);
      },
    );
  }

  Widget _shell(BuildContext context) {
    final l = context.l10n;
    final pages = [
      DashboardScreen(onOpenSettings: () => Navigator.of(context).pushNamed(Routes.settings)),
      const TripHistoryScreen(key: ValueKey('trips'), embedded: true),
      const ProfileScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: _BottomNav(
        index: _tab,
        onTap: (i) {
          HapticFeedback.selectionClick();
          setState(() => _tab = i);
        },
        items: [
          (Icons.home_rounded, l.navHome),
          (Icons.directions_car_filled_outlined, l.navTrips),
          (Icons.person_rounded, l.navProfile),
        ],
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.onTap, required this.items});
  final int index;
  final ValueChanged<int> onTap;
  final List<(IconData, String)> items;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.bgElevated,
      border: Border(top: BorderSide(color: AppColors.borderSoft)),
    ),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: 64,
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: Semantics(
                  selected: i == index,
                  button: true,
                  label: items[i].$2,
                  child: InkWell(
                    onTap: () => onTap(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          items[i].$1,
                          color: i == index ? AppColors.cyan : AppColors.textMuted,
                          size: 26,
                          shadows: i == index ? [Shadow(color: AppColors.cyan, blurRadius: 12)] : null,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          items[i].$2,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                            color: i == index ? AppColors.cyan : AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
