import 'dart:io' show Platform;

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/constants/app_info.dart';
import '../../../core/diagnostics/diag_log.dart';
import '../../../core/routing/routes.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/routing/app_scope.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/glow_widgets.dart';
import '../../drowsiness/domain/drowsiness_config.dart';
import '../../emergency/data/contacts_repository.dart';
import '../../emergency/domain/emergency_models.dart';
import '../../emergency/domain/emergency_workflow.dart';
import '../../trips/domain/trip_models.dart';
import '../domain/app_settings.dart';
import 'settings_screen.dart';

// ---------------------------------------------------------------------------
// Emergency contacts
// ---------------------------------------------------------------------------

class ContactsScreen extends StatelessWidget {
  const ContactsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final app = context.scope.app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final list = app.contacts;
        return SettingsPage(title: l.contactsTitle, children: [
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 30),
              child: Column(children: [
                Icon(Icons.contact_phone_outlined, size: 56, color: AppColors.textFaint),
                const SizedBox(height: 8),
                Text(l.contactsEmpty, style: TextStyle(color: AppColors.textMuted)),
              ]),
            ),
          for (var i = 0; i < list.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlowCard(
                glow: i == 0 ? AppColors.orange : null,
                padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                child: Row(children: [
                  CircleAvatar(
                    backgroundColor: AppColors.orange.withValues(alpha: 0.25),
                    child: Text('${i + 1}', style: TextStyle(color: AppColors.orange, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(list[i].name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      Text(list[i].phone,
                          textDirection: TextDirection.ltr, style: TextStyle(color: AppColors.textMuted)),
                      Text(i == 0 ? l.contactPrimary : l.contactPriority(i + 1),
                          style: TextStyle(fontSize: 12, color: i == 0 ? AppColors.orange : AppColors.textFaint)),
                    ]),
                  ),
                  if (i > 0)
                    IconButton(
                      tooltip: l.contactMoveUp,
                      icon: Icon(Icons.arrow_upward_rounded, color: AppColors.cyan),
                      onPressed: () {
                        final m = [...list];
                        final c = m.removeAt(i);
                        m.insert(i - 1, c);
                        app.saveContacts(m);
                      },
                    ),
                  IconButton(
                    tooltip: l.edit,
                    icon: Icon(Icons.edit_rounded, color: AppColors.textMuted),
                    onPressed: () => _edit(context, list[i]),
                  ),
                  IconButton(
                    tooltip: l.delete,
                    icon: Icon(Icons.delete_outline_rounded, color: AppColors.red),
                    onPressed: () async {
                      final ok = await _confirm(context, l.contactDeleteConfirm(list[i].name));
                      if (ok) await app.saveContacts([...list]..removeAt(i));
                    },
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 10),
          GlowButton(
            label: list.length >= ContactsRepository.maxContacts ? l.contactMax : l.contactAdd,
            color: AppColors.cyan,
            colorEnd: AppColors.blue,
            textColor: AppColors.bgDeep,
            icon: Icons.person_add_rounded,
            onPressed: list.length >= ContactsRepository.maxContacts ? null : () => _edit(context, null),
          ),
        ]);
      },
    );
  }

  Future<void> _edit(BuildContext context, EmergencyContact? existing) async {
    final app = context.scope.app;
    final result = await showModalBottomSheet<EmergencyContact>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgElevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _ContactForm(existing: existing),
    );
    if (result == null) return;
    final list = [...app.contacts];
    final idx = list.indexWhere((c) => c.id == result.id);
    if (idx >= 0) {
      list[idx] = result;
    } else {
      list.add(result);
    }
    await app.saveContacts(list);
    // Ask for SMS/call permissions now so emergencies don't block on them.
    await PermissionService().requestEmergencyPermissions();
  }
}

class _ContactForm extends StatefulWidget {
  const _ContactForm({this.existing});
  final EmergencyContact? existing;
  @override
  State<_ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends State<_ContactForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _phone = TextEditingController(text: widget.existing?.phone ?? '+974');
  late final _rel = TextEditingController(text: widget.existing?.relation);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _rel.dispose();
    super.dispose();
  }

  /// Prefills the form from the system contact picker. The user still
  /// reviews and saves; validation is unchanged.
  Future<void> _pick() async {
    final l = context.l10n;
    final picked = await context.scope.native.pickContact();
    if (!mounted) return;
    if (picked == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(l.contactPickNone)));
      return;
    }
    setState(() {
      final name = validateName(picked.name);
      if (name != null) _name.text = name;
      _phone.text = cleanPickedPhone(picked.phone);
    });
    _form.currentState?.validate();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: Form(
        key: _form,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(widget.existing == null ? l.contactAdd : l.contactEdit,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.contacts_rounded),
              label: Text(l.contactPickFromPhone),
              onPressed: _pick,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _name,
            maxLength: 60,
            decoration: InputDecoration(labelText: l.contactName),
            validator: (v) => validateName(v ?? '') == null ? l.contactInvalidName : null,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            maxLength: 20,
            decoration: InputDecoration(labelText: l.contactPhone),
            validator: (v) => normalisePhone(v ?? '') == null ? l.contactInvalidPhone : null,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _rel,
            maxLength: 30,
            decoration: InputDecoration(labelText: l.contactRelation),
          ),
          const SizedBox(height: 12),
          GlowButton(
            label: l.save,
            color: AppColors.cyan,
            colorEnd: AppColors.blue,
            textColor: AppColors.bgDeep,
            onPressed: () {
              if (!_form.currentState!.validate()) return;
              Navigator.pop(
                context,
                EmergencyContact(
                  id: widget.existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
                  name: validateName(_name.text)!,
                  phone: normalisePhone(_phone.text)!,
                  priority: widget.existing?.priority ?? 99,
                  relation: (validateName(_rel.text) ?? ''),
                ),
              );
            },
          ),
        ]),
      ),
    );
  }
}

Future<bool> _confirm(BuildContext context, String text) async {
  final l = context.l10n;
  return await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(text),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text(l.delete, style: TextStyle(color: AppColors.red))),
          ],
        ),
      ) ??
      false;
}

// ---------------------------------------------------------------------------
// Emergency settings
// ---------------------------------------------------------------------------

class EmergencySettingsScreen extends StatefulWidget {
  const EmergencySettingsScreen({super.key});
  @override
  State<EmergencySettingsScreen> createState() => _EmergencySettingsScreenState();
}

class _EmergencySettingsScreenState extends State<EmergencySettingsScreen> {
  late final TextEditingController _msg;
  late final TextEditingController _num;
  Map<AppPermission, PermissionStatus> _perm = {};
  List<EmergencyRecord> _history = [];

  @override
  void initState() {
    super.initState();
    final s = context.scope.app.settings;
    _msg = TextEditingController(text: s.emergencyMessage);
    _num = TextEditingController(text: s.emergencyNumber);
    _refresh();
  }

  Future<void> _refresh() async {
    final trips = context.scope.trips;
    final p = await PermissionService().statuses();
    final h = await trips.emergencies();
    if (mounted) {
      setState(() {
        _perm = p;
        _history = h;
      });
    }
  }

  @override
  void dispose() {
    _msg.dispose();
    _num.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final app = context.scope.app;
    final locale = Localizations.localeOf(context).toString();
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final s = app.settings;
        void up(AppSettings n) => app.update(n);
        return SettingsPage(title: l.setEmergency, children: [
          SwitchRow(title: l.emgCrashDetection, value: s.crashDetection, onChanged: (v) => up(s.copyWith(crashDetection: v))),
          _SliderRow(
            title: l.emgCrashCountdown,
            valueLabel: l.emgSeconds(s.crashCountdownSec),
            value: s.crashCountdownSec.toDouble(),
            min: 10,
            max: 60,
            divisions: 10,
            onChanged: (v) => up(s.copyWith(crashCountdownSec: v.round())),
          ),
          _SliderRow(
            title: l.emgSosCountdown,
            valueLabel: l.emgSeconds(s.sosCountdownSec),
            value: s.sosCountdownSec.toDouble(),
            min: 0,
            max: 15,
            divisions: 15,
            onChanged: (v) => up(s.copyWith(sosCountdownSec: v.round())),
          ),
          SwitchRow(title: l.emgCallPrimary, value: s.callPrimaryContact, onChanged: (v) => up(s.copyWith(callPrimaryContact: v))),
          SwitchRow(title: l.emgCriticalToSos, value: s.criticalToSos, onChanged: (v) => up(s.copyWith(criticalToSos: v))),
          const SizedBox(height: 6),
          TextField(
            controller: _num,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            maxLength: 15,
            decoration: InputDecoration(labelText: l.emgNumber, helperText: l.emgNumberHint, helperMaxLines: 2),
            onChanged: (v) {
              final t = v.trim();
              if (RegExp(r'^[0-9+]{2,15}$').hasMatch(t)) up(s.copyWith(emergencyNumber: t));
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _msg,
            maxLength: 300,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: l.emgMessage,
              helperText: l.emgMessageHint,
              hintText: s.locale == 'ar' ? EmergencyConfig.defaultTemplateAr : EmergencyConfig.defaultTemplateEn,
              hintMaxLines: 4,
            ),
            onChanged: (v) => up(s.copyWith(emergencyMessage: v)),
          ),
          const SizedBox(height: 8),
          GlowButton(
            label: l.emgTest,
            color: AppColors.cyan,
            filled: false,
            height: 50,
            fontSize: 16,
            icon: Icons.science_outlined,
            onPressed: () async {
              final em = context.scope.emergency;
              final loc = context.scope.session.location;
              final fix = await loc.currentFix(const Duration(seconds: 5));
              if (!context.mounted) return;
              await showDialog<void>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text(l.emgTestResult, style: const TextStyle(fontSize: 16)),
                  content: SelectableText(em.buildMessage(fix)),
                  actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(l.close))],
                ),
              );
            },
          ),
          if (Platform.isAndroid) ...[
            SectionLabel(l.prPermissions),
            _PermRow(label: l.emgSmsPermission, status: _perm[AppPermission.sms], onTap: () async {
              await PermissionService().request(AppPermission.sms);
              _refresh();
            }),
            _PermRow(label: l.emgCallPermission, status: _perm[AppPermission.phone], onTap: () async {
              await PermissionService().request(AppPermission.phone);
              _refresh();
            }),
          ],
          SectionLabel(l.emgHistory),
          if (_history.isEmpty)
            Text(l.emgHistoryEmpty, style: TextStyle(color: AppColors.textMuted))
          else
            for (final h in _history)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlowCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      '${Fmt(locale).dateTime(h.time)} • ${_trigger(l, h.trigger)} • '
                      '${h.outcome == 'cancelled' ? l.outcomeCancelled : l.outcomeCompleted}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(h.summary, textDirection: TextDirection.ltr, style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ]),
                ),
              ),
        ]);
      },
    );
  }

  String _trigger(AppLocalizations l, String t) => switch (t) {
        'crash' => l.triggerCrash,
        'critical' => l.triggerCritical,
        _ => l.triggerManual,
      };
}

class _PermRow extends StatelessWidget {
  const _PermRow({required this.label, required this.status, required this.onTap});
  final String label;
  final PermissionStatus? status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final granted = status?.isGranted ?? false;
    final permanent = status?.isPermanentlyDenied ?? false;
    return SettingsTile(
      icon: granted ? Icons.check_circle_rounded : Icons.error_outline_rounded,
      iconColor: granted ? AppColors.green : AppColors.orange,
      title: label,
      subtitle: granted ? l.permGranted : (permanent ? l.permPermanentlyDenied : l.permDenied),
      onTap: permanent ? () => PermissionService().openSystemSettings() : (granted ? null : onTap),
      trailing: granted ? const SizedBox.shrink() : null,
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.title,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
  });
  final String title;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GlowCard(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600))),
              Text(valueLabel, style: TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w700)),
            ]),
            Slider(value: value.clamp(min, max), min: min, max: max, divisions: divisions, onChanged: onChanged),
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------
// Alerts
// ---------------------------------------------------------------------------

class AlertSettingsScreen extends StatelessWidget {
  const AlertSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final sc = context.scope;
    return ListenableBuilder(
      listenable: sc.app,
      builder: (context, _) {
        final s = sc.app.settings;
        final cfg = s.drowsinessConfig;
        void up(AppSettings n) => sc.app.update(n);
        return SettingsPage(title: l.setAlerts, children: [
          SwitchRow(title: l.alSound, value: s.soundEnabled, onChanged: (v) => up(s.copyWith(soundEnabled: v))),
          _SliderRow(
            title: l.alVolume,
            valueLabel: '${(s.volume * 100).round()}%',
            value: s.volume,
            min: 0.1,
            max: 1,
            divisions: 9,
            onChanged: (v) => up(s.copyWith(volume: v)),
          ),
          SwitchRow(title: l.alVibration, value: s.vibration, onChanged: (v) => up(s.copyWith(vibration: v))),
          SectionLabel(l.alSensitivity),
          GlowCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SegmentedButton<Sensitivity>(
                segments: [
                  ButtonSegment(value: Sensitivity.low, label: Text(l.sensLow)),
                  ButtonSegment(value: Sensitivity.normal, label: Text(l.sensNormal)),
                  ButtonSegment(value: Sensitivity.high, label: Text(l.sensHigh)),
                ],
                selected: {s.sensitivity},
                onSelectionChanged: (v) => up(s.copyWith(sensitivity: v.first)),
              ),
              const SizedBox(height: 8),
              Text(l.alSensitivityHint, style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
            ]),
          ),
          SectionLabel(l.alThresholds),
          GlowCard(
            child: Column(children: [
              _kv(l.alClosureEarly, l.alMs(cfg.earlyClosureMs)),
              _kv(l.alClosureCritical, l.alMs(cfg.criticalClosureMs)),
              _kv('PERCLOS', '${(cfg.perclosEarly * 100).round()}% / ${(cfg.perclosCritical * 100).round()}%'),
              _kv(l.monYawns, '≥ ${cfg.yawnsEarly} / ${cfg.yawnWindowMin} min'),
              _kv(l.monNods, '≥ ${cfg.nodsEarly} / ${cfg.nodWindowMin} min'),
            ]),
          ),
          const SizedBox(height: 14),
          GlowButton(
            label: l.alTest,
            color: AppColors.orange,
            filled: false,
            icon: Icons.volume_up_rounded,
            height: 50,
            fontSize: 16,
            onPressed: () async {
              await sc.native.startAlarm(critical: false, volume: s.volume, vibrate: s.vibration, sound: true);
              await Future<void>.delayed(const Duration(seconds: 2));
              await sc.native.stopAlarm();
            },
          ),
        ]);
      },
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(k, style: TextStyle(color: AppColors.textMuted))),
          Text(v, textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );
}

// ---------------------------------------------------------------------------
// Camera
// ---------------------------------------------------------------------------

class CameraSettingsScreen extends StatefulWidget {
  const CameraSettingsScreen({super.key});
  @override
  State<CameraSettingsScreen> createState() => _CameraSettingsScreenState();
}

class _CameraSettingsScreenState extends State<CameraSettingsScreen> {
  PermissionStatus? _cam;
  int? _count;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final st = await PermissionService().status(AppPermission.camera);
    int? n;
    try {
      n = (await availableCameras()).length;
    } catch (_) {}
    if (mounted) {
      setState(() {
        _cam = st;
        _count = n;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final app = context.scope.app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final s = app.settings;
        return SettingsPage(title: l.setCamera, children: [
          _PermRow(label: l.camPermission, status: _cam, onTap: () async {
            await PermissionService().request(AppPermission.camera);
            _load();
          }),
          SectionLabel(l.camLens),
          GlowCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SegmentedButton<CameraLens>(
                segments: [
                  ButtonSegment(value: CameraLens.front, label: Text(l.camFront), icon: const Icon(Icons.camera_front_rounded)),
                  ButtonSegment(value: CameraLens.back, label: Text(l.camBack), icon: const Icon(Icons.camera_rear_rounded)),
                ],
                selected: {s.cameraLens},
                onSelectionChanged: (v) => app.update(s.copyWith(cameraLens: v.first)),
              ),
              if (_count != null) ...[
                const SizedBox(height: 8),
                Text(l.camDetectedCameras(_count!), style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              ],
            ]),
          ),
          const SizedBox(height: 8),
          SwitchRow(title: l.camAutoStart, value: s.autoStartMonitoring, onChanged: (v) => app.update(s.copyWith(autoStartMonitoring: v))),
          SwitchRow(title: l.camKeepScreen, value: s.keepScreenOn, onChanged: (v) => app.update(s.copyWith(keepScreenOn: v))),
          SectionLabel(l.camExternal),
          GlowCard(
            child: Row(children: [
              Icon(Icons.usb_rounded, color: AppColors.textMuted),
              const SizedBox(width: 12),
              Expanded(child: Text(l.camExternalInfo, style: TextStyle(color: AppColors.textMuted, fontSize: 13))),
            ]),
          ),
        ]);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Privacy & security
// ---------------------------------------------------------------------------

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});
  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> with WidgetsBindingObserver {
  Map<AppPermission, PermissionStatus> _perm = {};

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

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final p = await PermissionService().statuses();
    if (mounted) setState(() => _perm = p);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final sc = context.scope;
    String name(AppPermission p) => switch (p) {
          AppPermission.camera => l.permCamera,
          AppPermission.location => l.permLocation,
          AppPermission.activity => l.permActivity,
          AppPermission.notifications => l.permNotifications,
          AppPermission.sms => l.permSms,
          AppPermission.phone => l.permPhone,
          AppPermission.overlay => l.permOverlay,
        };
    return ListenableBuilder(
      listenable: sc.app,
      builder: (context, _) {
        final s = sc.app.settings;
        return SettingsPage(title: l.setPrivacy, children: [
          GlowCard(
            glow: AppColors.green,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.lock_rounded, color: AppColors.green),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.prLocal, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(l.prLocalInfo, style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          SwitchRow(
            title: l.prStoreRoute,
            subtitle: l.prStoreRouteHint,
            value: s.storeRoute,
            onChanged: (v) => sc.app.update(s.copyWith(storeRoute: v)),
          ),
          SwitchRow(
            title: l.prMapTiles,
            subtitle: l.prMapTilesHint,
            value: s.loadMapTiles,
            onChanged: (v) => sc.app.update(s.copyWith(loadMapTiles: v)),
          ),
          _SliderRow(
            title: l.prRetention,
            valueLabel: l.prDays(s.retentionDays),
            value: s.retentionDays.toDouble(),
            min: 7,
            max: 365,
            divisions: 51,
            onChanged: (v) => sc.app.update(s.copyWith(retentionDays: v.round())),
          ),
          const SizedBox(height: 6),
          GlowButton(
            label: l.prDeleteTrips,
            color: AppColors.red,
            filled: false,
            height: 50,
            fontSize: 16,
            icon: Icons.delete_forever_rounded,
            onPressed: () async {
              if (!await _confirm(context, l.prDeleteTripsConfirm)) return;
              await sc.trips.deleteAllTrips();
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.prDeleted)));
            },
          ),
          const SizedBox(height: 10),
          GlowButton(
            label: l.prDeleteEmergency,
            color: AppColors.red,
            filled: false,
            height: 50,
            fontSize: 16,
            icon: Icons.delete_sweep_rounded,
            onPressed: () async {
              if (!await _confirm(context, l.prDeleteEmergency)) return;
              await sc.trips.deleteEmergencyHistory();
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.prDeleted)));
            },
          ),
          SectionLabel(l.prPermissions),
          for (final e in _perm.entries)
            _PermRow(label: name(e.key), status: e.value, onTap: () async {
              await PermissionService().request(e.key);
              _load();
            }),
          TextButton.icon(
            onPressed: () => PermissionService().openSystemSettings(),
            icon: const Icon(Icons.open_in_new_rounded),
            label: Text(l.prOpenSystemSettings),
          ),
        ]);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// General / About
// ---------------------------------------------------------------------------

class GeneralSettingsScreen extends StatelessWidget {
  const GeneralSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final app = context.scope.app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final s = app.settings;
        return SettingsPage(title: l.setGeneral, children: [
          SectionLabel(l.genLanguage),
          GlowCard(
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'ar', label: Text(l.genArabic)),
                ButtonSegment(value: 'en', label: Text(l.genEnglish)),
              ],
              selected: {s.locale},
              onSelectionChanged: (v) => app.update(s.copyWith(locale: v.first)),
            ),
          ),
          SectionLabel(l.genTheme),
          GlowCard(
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (v, label) in [
                (AppThemeVariant.system, l.genThemeAuto),
                (AppThemeVariant.light, l.genThemeLight),
                (AppThemeVariant.navy, l.genThemeNavy),
                (AppThemeVariant.black, l.genThemeBlack),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: s.theme == v,
                  onSelected: (_) => app.update(s.copyWith(theme: v)),
                ),
            ]),
          ),
          const SizedBox(height: 10),
          SwitchRow(
            title: l.genAutoDetect,
            value: s.autoDetectDriving,
            onChanged: (v) async {
              if (v) await PermissionService().requestSessionPermissions();
              await app.update(s.copyWith(autoDetectDriving: v));
            },
          ),
          SwitchRow(
            title: l.askOnDrivingTitle,
            subtitle: l.askOnDrivingHint,
            value: s.askOnDriving,
            onChanged: s.autoDetectDriving ? (v) => app.update(s.copyWith(askOnDriving: v)) : null,
          ),
        ]);
      },
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return SettingsPage(title: l.setAbout, children: [
      GlowCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text(AppInfo.name, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          Text(l.settingsVersion(AppInfo.version), style: TextStyle(color: AppColors.textMuted)),
          const SizedBox(height: 12),
          Text(l.aboutText, style: const TextStyle(height: 1.6)),
        ]),
      ),
      const SizedBox(height: 12),
      SettingsTile(
        icon: Icons.description_outlined,
        title: l.aboutLicenses,
        onTap: () => showLicensePage(context: context, applicationName: AppInfo.name, applicationVersion: AppInfo.version),
      ),
      if (kDiagnosticsBuild)
        SettingsTile(icon: Icons.bug_report_rounded, iconColor: AppColors.orange, title: 'Diagnostics', route: Routes.diagnostics),
    ]);
  }
}
