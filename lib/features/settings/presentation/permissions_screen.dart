import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/routing/app_scope.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/glow_widgets.dart';
import 'settings_screen.dart';

/// Shown once on first launch (after the profile is created): every
/// permission the app uses, whether it is on, and a button to turn it on.
/// Nothing is requested automatically; the driver chooses each one.
class PermissionsIntroScreen extends StatefulWidget {
  const PermissionsIntroScreen({super.key, this.service});

  /// Injectable for tests.
  final PermissionService? service;

  @override
  State<PermissionsIntroScreen> createState() => _PermissionsIntroScreenState();
}

class _PermissionsIntroScreenState extends State<PermissionsIntroScreen> with WidgetsBindingObserver {
  late final PermissionService _svc = widget.service ?? PermissionService();
  Map<AppPermission, PermissionStatus> _perm = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from system settings: show the new state.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    Map<AppPermission, PermissionStatus> p;
    try {
      p = await _svc.statuses();
    } catch (_) {
      // No permission plugin (tests, unsupported platform): show nothing
      // rather than claim a status we could not read.
      p = {};
    }
    if (mounted) setState(() => _perm = p);
  }

  Future<void> _enable(AppPermission p, PermissionStatus? st) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (st?.isPermanentlyDenied ?? false) {
        await _svc.openSystemSettings();
      } else {
        await _svc.request(p);
      }
    } catch (_) {
      // Ignore: the row keeps showing "not allowed".
    } finally {
      if (mounted) setState(() => _busy = false);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final app = context.scope.app;
    (String, String, IconData) info(AppPermission p) => permissionInfo(l, p);
    final allGranted = _perm.isNotEmpty && _perm.values.every((s) => s.isGranted);
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final s = app.settings;
        return Scaffold(
          body: SafeArea(
            child: Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), children: [
                  Text(l.permIntroTitle, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(l.permIntroText, style: TextStyle(color: AppColors.textMuted, height: 1.5)),
                  const SizedBox(height: 16),
                  if (allGranted)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        Icon(Icons.check_circle_rounded, color: AppColors.green),
                        const SizedBox(width: 8),
                        Text(l.permAllGranted, style: TextStyle(color: AppColors.green, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  for (final e in _perm.entries)
                    PermissionRow(
                      key: ValueKey('perm-${e.key.name}'),
                      title: info(e.key).$1,
                      why: info(e.key).$2,
                      icon: info(e.key).$3,
                      status: e.value,
                      onEnable: _busy ? null : () => _enable(e.key, e.value),
                    ),
                  const SizedBox(height: 8),
                  SwitchRow(
                    title: l.askOnDrivingTitle,
                    subtitle: l.askOnDrivingHint,
                    value: s.askOnDriving,
                    onChanged: (v) => app.update(s.copyWith(askOnDriving: v)),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: GlowButton(
                  key: const ValueKey('perm-continue'),
                  label: l.permContinue,
                  color: AppColors.cyan,
                  height: 54,
                  fontSize: 18,
                  onPressed: () => app.update(app.settings.copyWith(permissionsIntroSeen: true)),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// Name, reason and icon of a permission, as the driver sees it.
(String, String, IconData) permissionInfo(AppLocalizations l, AppPermission p) => switch (p) {
      AppPermission.camera => (l.permCamera, l.permWhyCamera, Icons.videocam_rounded),
      AppPermission.location => (l.permLocation, l.permWhyLocation, Icons.location_on_rounded),
      AppPermission.activity => (l.permActivity, l.permWhyActivity, Icons.directions_car_rounded),
      AppPermission.notifications => (l.permNotifications, l.permWhyNotifications, Icons.notifications_rounded),
      AppPermission.sms => (l.permSms, l.permWhySms, Icons.sms_rounded),
      AppPermission.phone => (l.permPhone, l.permWhyPhone, Icons.call_rounded),
      AppPermission.overlay => (l.permOverlay, l.permWhyOverlay, Icons.picture_in_picture_alt_rounded),
    };

/// Permissions that are off, read once. Empty when all are on or when the
/// status cannot be read (never claims a permission is off without knowing).
Future<List<AppPermission>> missingPermissions(PermissionService svc) async {
  try {
    final st = await svc.statuses();
    return [for (final e in st.entries) if (!e.value.isGranted) e.key];
  } catch (_) {
    return const [];
  }
}

/// Opening the app with some permissions off: a window listing only those,
/// each with its own button. Nothing is requested without a tap. Closes by
/// itself once all of them are on; "Later" closes it until the next launch.
class MissingPermissionsDialog extends StatefulWidget {
  const MissingPermissionsDialog({super.key, required this.service});
  final PermissionService service;

  /// Shows the window if at least one permission is off.
  static Future<void> showIfNeeded(BuildContext context, PermissionService svc) async {
    final missing = await missingPermissions(svc);
    if (missing.isEmpty || !context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => MissingPermissionsDialog(service: svc),
    );
  }

  @override
  State<MissingPermissionsDialog> createState() => _MissingPermissionsDialogState();
}

class _MissingPermissionsDialogState extends State<MissingPermissionsDialog> with WidgetsBindingObserver {
  Map<AppPermission, PermissionStatus> _perm = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from system settings (overlay, permanently denied): re-read.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    Map<AppPermission, PermissionStatus> p;
    try {
      p = await widget.service.statuses();
    } catch (_) {
      p = {};
    }
    if (!mounted) return;
    final off = {for (final e in p.entries) if (!e.value.isGranted) e.key: e.value};
    if (off.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _perm = off);
  }

  Future<void> _enable(AppPermission p, PermissionStatus st) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (st.isPermanentlyDenied) {
        await widget.service.openSystemSettings();
      } else {
        await widget.service.request(p);
      }
    } catch (_) {
      // The row keeps showing "not allowed".
    } finally {
      if (mounted) setState(() => _busy = false);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final size = MediaQuery.sizeOf(context);
    return AlertDialog(
      key: const ValueKey('missing-perms'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: Row(children: [
        Icon(Icons.warning_amber_rounded, color: AppColors.orange),
        const SizedBox(width: 8),
        Expanded(child: Text(l.permMissingTitle)),
      ]),
      content: SizedBox(
        width: size.width,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: size.height * 0.55),
          child: ListView(shrinkWrap: true, children: [
            Text(l.permMissingText, style: TextStyle(color: AppColors.textMuted, height: 1.5)),
            const SizedBox(height: 12),
            for (final e in _perm.entries)
              PermissionRow(
                key: ValueKey('missing-${e.key.name}'),
                title: permissionInfo(l, e.key).$1,
                why: permissionInfo(l, e.key).$2,
                icon: permissionInfo(l, e.key).$3,
                status: e.value,
                onEnable: _busy ? null : () => _enable(e.key, e.value),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('missing-later'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.permLater),
        ),
      ],
    );
  }
}

class PermissionRow extends StatelessWidget {
  const PermissionRow({
    super.key,
    required this.title,
    required this.why,
    required this.icon,
    required this.status,
    required this.onEnable,
  });
  final String title;
  final String why;
  final IconData icon;
  final PermissionStatus status;
  final VoidCallback? onEnable;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final granted = status.isGranted;
    final permanent = status.isPermanentlyDenied;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlowCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(children: [
          Icon(icon, color: granted ? AppColors.green : AppColors.orange),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(why, style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.4)),
              const SizedBox(height: 4),
              Text(
                granted ? l.permGranted : (permanent ? l.permPermanentlyDenied : l.permDenied),
                style: TextStyle(
                    color: granted ? AppColors.green : AppColors.orange, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ]),
          ),
          if (!granted)
            TextButton(
              onPressed: onEnable,
              child: Text(permanent ? l.prOpenSystemSettings : l.permEnable),
            )
          else
            Icon(Icons.check_circle_rounded, color: AppColors.green),
        ]),
      ),
    );
  }
}
