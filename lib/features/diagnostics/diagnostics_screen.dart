import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_info.dart';
import '../../core/diagnostics/diag_log.dart';
import '../../core/routing/app_scope.dart';
import '../../core/services/permission_service.dart';
import '../../core/theme/app_theme.dart';
import '../driver_monitoring/data/camera_face_analyzer.dart';
import '../driver_monitoring/domain/attention_tracker.dart';
import '../driving_detection/domain/driving_detector.dart';
import '../emergency/domain/emergency_models.dart';
import '../drowsiness/domain/drowsiness_engine.dart';

/// Developer diagnostics (diagnostic builds only). Shows the real runtime
/// values of every stage: camera → frame → ML Kit → tracker → engine →
/// alarm → UI overlay. Nothing here is simulated.
class DiagnosticsScreen extends StatelessWidget {
  const DiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sc = context.scope;
    final s = sc.session;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Scaffold(
        backgroundColor: AppColors.bgDeep,
        appBar: AppBar(
          backgroundColor: AppColors.bgDeep,
          title: const Text('Diagnostics', style: TextStyle(fontWeight: FontWeight.w700)),
          actions: [
            IconButton(
              tooltip: 'Share report',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: () => s.native.shareText(buildReport(context)),
            ),
          ],
        ),
        body: ListenableBuilder(
          listenable: Listenable.merge([s, s.camera, diagLog]),
          builder: (context, _) {
            final cam = s.camera;
            final st = cam.stats;
            final a = s.attention;
            final e = s.alertState;
            final running = cam.state == CameraState.running;
            final ds = s.drivingStatus;
            final act = s.lastActivity;
            final gps = s.location.last;
            return ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 24), children: [
              const _Steps(),
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.blue),
                  icon: const Icon(Icons.videocam_outlined),
                  label: const Text('A. Camera only (NO trip)'),
                  onPressed: running || s.isSessionActive
                      ? null
                      : () async {
                          await PermissionService().requestSessionPermissions();
                          await s.debugStartCameraWithoutSession();
                        },
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.cyan),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('B. Start manual trip + camera'),
                  onPressed: s.isSessionActive
                      ? null
                      : () async {
                          await PermissionService().requestSessionPermissions();
                          await s.startManualSession();
                          if (!s.isMonitoring) await s.startMonitoring();
                        },
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                  icon: const Icon(Icons.stop_rounded),
                  label: const Text('C. End trip'),
                  onPressed: s.isSessionActive ? s.stopSession : null,
                ),
                OutlinedButton(
                  onPressed: running && !s.isSessionActive ? s.stopMonitoring : null,
                  child: const Text('Stop camera'),
                ),
              ]),
              const SizedBox(height: 8),
              if (running && cam.controller != null && cam.controller!.value.isInitialized)
                Center(
                  child: SizedBox(
                    height: 160,
                    child: AspectRatio(
                      aspectRatio: 1 / cam.controller!.value.aspectRatio,
                      child: ClipRRect(borderRadius: BorderRadius.circular(10), child: CameraPreview(cam.controller!)),
                    ),
                  ),
                ),
              _Section('0. Driving session', [
                ('session active', s.isSessionActive ? 'YES${ds.manual ? ' (manual)' : ' (automatic)'}' : 'no',
                    s.isSessionActive ? _ok : null),
                ('detector state', ds.state.name, ds.state == DrivingState.driving ? _ok : null),
                ('evidence', ds.evidence.name, null),
                ('verification progress', '${(ds.progress * 100).floor()}%', null),
                ('evidence strength', ds.confidence.toStringAsFixed(2), null),
                ('activity', act == null ? 'none received' : '${act.type.name} ${act.confidence}% (${_ago(act.time)})', null),
                ('GPS speed', gps == null ? 'no fix' : '${(gps.speedMps * 3.6).toStringAsFixed(1)} km/h ±${gps.speedAccuracyMps?.toStringAsFixed(1) ?? '?'} m/s (${_ago(gps.time)})',
                    gps == null ? _warn : null),
                ('sensors / auto-detect', '${s.sensorsOn ? 'on' : 'off'} / ${s.settings.autoDetectDriving ? 'on' : 'off'}', null),
                ('restart suppressed', s.driving.suppressed ? 'yes (manual stop)' : 'no', null),
                ('vibration (info only)', s.driving.vibration.toStringAsFixed(2), null),
              ]),
              _Section('1. Camera', [
                ('state', cam.state.name, cam.state == CameraState.running ? _ok : _bad),
                ('error code', cam.errorCode ?? '-', cam.errorCode == null ? null : _bad),
                ('preview size', st.previewSize ?? '-', null),
                ('sensor orientation', '${st.sensorOrientation ?? '-'}°', null),
                ('rotation used', '${st.rotationUsed ?? '-'}° ${st.rotationLocked ? '(locked: face found)' : '(probing)'}', st.rotationLocked ? _ok : _warn),
              ]),
              _Section('2. Frames', [
                ('format', '${st.formatGroup ?? '-'} (raw ${st.formatRaw ?? '-'})', null),
                ('planes', '${st.planeCount ?? '-'}', null),
                ('size / bytes', '${st.width ?? '-'}x${st.height ?? '-'} / ${st.bytes ?? '-'}', null),
                ('received', '${st.framesReceived}', st.framesReceived > 0 ? _ok : _bad),
                ('processed by ML Kit', '${st.framesProcessed}', st.framesProcessed > 0 ? _ok : _bad),
                ('analysis FPS', cam.fps.toStringAsFixed(1), cam.fps >= 5 ? _ok : _warn),
                ('ML Kit latency', st.lastLatencyMs == null ? '-' : '${st.lastLatencyMs} ms', null),
                ('conversion failures', '${st.conversionFailures}', st.conversionFailures == 0 ? null : _bad),
                ('detector errors', '${st.detectorErrors}', st.detectorErrors == 0 ? null : _bad),
                ('last error', st.lastError ?? '-', st.lastError == null ? null : _bad),
              ]),
              _Section('3. Face (ML Kit)', [
                ('faces in last frame', '${st.facesInLastFrame ?? '-'}', (st.facesInLastFrame ?? 0) > 0 ? _ok : _warn),
                ('frames with face', '${st.framesWithFace}', null),
                ('no-face streak', '${st.consecutiveNoFace} frames', st.consecutiveNoFace > 24 ? _warn : null),
                ('face width / image', _f(st.faceWidthRatio), null),
                ('eye-open prob L / R', '${_f(st.leftEyeOpen)} / ${_f(st.rightEyeOpen)}', null),
                ('EAR L / R', '${_f(st.leftEar, 3)} / ${_f(st.rightEar, 3)}', null),
                ('mouth ratio (MAR)', _f(st.mar), null),
                ('yaw / pitch / roll', '${_f(st.yaw, 0)}° / ${_f(st.pitch, 0)}° / ${_f(st.roll, 0)}°', null),
                ('quality', '${_f(st.quality)} (min ${s.tracker.minQuality.toStringAsFixed(2)})',
                    (st.quality ?? 0) >= s.tracker.minQuality ? _ok : _warn),
              ]),
              _Section('4. Tracker', [
                ('tracking', a.tracking.name, a.tracking == TrackingStatus.ok ? _ok : _warn),
                ('eyes measurable', a.eyesMeasurable ? 'yes' : 'no', a.eyesMeasurable ? _ok : _warn),
                ('EAR baseline', _f(s.tracker.baselineEar, 3), null),
                ('EAR / baseline', _f(a.earRatio), null),
                ('openness (source)', '${_f(a.openness)} (${a.opennessSource.name})',
                    a.openness == null ? null : (a.openness! < s.tracker.closedThreshold ? _bad : _ok)),
                ('closed below', s.tracker.closedThreshold.toStringAsFixed(2), null),
                ('current closure', '${a.currentClosureMs} ms', a.currentClosureMs >= 1000 ? _bad : null),
                ('PERCLOS', a.perclos == null ? 'collecting…' : '${(a.perclos! * 100).toStringAsFixed(0)}%', null),
                ('blinks / min', _f(a.blinksPerMinute, 0), null),
                ('long closures', '${a.longClosures}', null),
                ('yawns / nods', '${a.yawnsInWindow} / ${a.nodsInWindow}', null),
                ('head', '${a.headState.name} down=${a.headDownMs}ms away=${a.awayMs}ms', null),
              ]),
              _Section('5. Drowsiness engine', [
                ('ALERT DECISION', s.alertDecision,
                    e.gate == AlertGate.authorized ? _ok : (e.gate == AlertGate.noSession ? null : _warn)),
                ('vehicle motion', '${e.motion.name}${s.debugTreatAsMoving ? ' (TEST OVERRIDE)' : ''}', null),
                ('fatigue evidence', 'long=${a.longClosuresInWindow} perclos=${a.perclos == null ? '-' : '${(a.perclos! * 100).round()}%'} '
                    'yawns=${a.yawnsInWindow} nods=${a.nodsInWindow}', null),
                ('long closures (5 min)', '${a.longClosuresInWindow} (orange at ${s.tracker.longClosuresEarly})', null),
                ('level', e.level.name, _levelColor(e.level.name)),
                ('active alert', e.activeAlert.name, _levelColor(e.activeAlert.name)),
                ('reasons', e.reasons.isEmpty ? '-' : e.reasons.map((r) => r.name).join(', '), null),
                ('escalation stage', '${e.escalationStage}', null),
                ('last alert raised', s.lastAlertAt == null ? 'never' : '${s.lastAlertLevel?.name} ${_ago(s.lastAlertAt!)} (${s.lastAlertReasons})', null),
              ]),
              _Section('6. Delivery', [
                ('UI overlay shown', '${uiAlertTrace.shown}${uiAlertTrace.changedAt == null ? '' : ' (${_ago(uiAlertTrace.changedAt!)})'}', null),
                ('alarms started', '${s.alarmsStarted} (no native report: ${s.alarmsWithoutReport})',
                    s.alarmsWithoutReport > 0 ? _bad : null),
                ('last alarm', s.lastAlarmAt == null ? 'never' : '${s.lastAlarmReport ?? 'NO NATIVE REPORT'} ${_ago(s.lastAlarmAt!)}',
                    s.lastAlarmReport == null ? null : (s.lastAlarmReport!.audible ? _ok : _bad)),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Test: treat vehicle as moving', style: TextStyle(fontSize: 14)),
                subtitle: Text('Allows testing the red eye-closure alarm while parked. Diagnostic build only.',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                value: s.debugTreatAsMoving,
                onChanged: (v) => s.debugTreatAsMoving = v,
              ),
              Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton(onPressed: () => s.debugTestAlarm(critical: false), child: const Text('Test early sound')),
                OutlinedButton(onPressed: () => s.debugTestAlarm(critical: true), child: const Text('Test critical sound')),
                OutlinedButton(onPressed: s.debugStopAlarm, child: const Text('Stop sound')),
                OutlinedButton(onPressed: diagLog.clear, child: const Text('Clear log')),
                OutlinedButton(onPressed: () => _testSms(context), child: const Text('Test SMS…')),
                OutlinedButton(
                    onPressed: () => _testSms(context, emergencyText: true),
                    child: const Text('Test emergency message…')),
              ]),
              const SizedBox(height: 12),
              _Section('7. Event log (latest first)', [
                for (final line in diagLog.lines.reversed.take(60)) ('', line, line.contains('ERROR') ? _bad : null),
              ]),
            ]);
          },
        ),
      ),
    );
  }

  static final _ok = AppColors.green;
  static final _warn = AppColors.orange;
  static final _bad = AppColors.red;

  static Color? _levelColor(String n) => switch (n) {
        'critical' => _bad,
        'early' => _warn,
        'normal' => _ok,
        _ => null,
      };

  static String _f(double? v, [int d = 2]) => v == null ? '-' : v.toStringAsFixed(d);

  static String _ago(DateTime t) {
    final s = DateTime.now().difference(t).inSeconds;
    return s < 60 ? '${s}s ago' : '${s ~/ 60}m ago';
  }

  /// Plain-text report for sharing: technical values only (no image, name,
  /// phone number or location).
  static String buildReport(BuildContext context) {
    final s = context.scope.session;
    final st = s.camera.stats;
    final a = s.attention;
    final e = s.alertState;
    final b = StringBuffer()
      ..writeln('SafeDrive AI diagnostics ${AppInfo.version} @ ${DateTime.now().toIso8601String()}')
      ..writeln('session: active=${s.isSessionActive} manual=${s.drivingStatus.manual} state=${s.drivingStatus.state.name} '
          'evidence=${s.drivingStatus.evidence.name} progress=${(s.drivingStatus.progress * 100).floor()}% '
          'conf=${s.drivingStatus.confidence.toStringAsFixed(2)} suppressed=${s.driving.suppressed}')
      ..writeln('activity: ${s.lastActivity == null ? 'none' : '${s.lastActivity!.type.name} ${s.lastActivity!.confidence}% age=${DateTime.now().difference(s.lastActivity!.time).inSeconds}s'} '
          'gps: ${s.location.last == null ? 'no fix' : '${(s.location.last!.speedMps * 3.6).toStringAsFixed(1)}km/h acc=${s.location.last!.speedAccuracyMps?.toStringAsFixed(1)}m/s age=${DateTime.now().difference(s.location.last!.time).inSeconds}s'} '
          'sensors=${s.sensorsOn}')
      ..writeln('decision: ${s.alertDecision}')
      ..writeln('camera=${s.camera.state.name} err=${s.camera.errorCode} preview=${st.previewSize} '
          'sensor=${st.sensorOrientation} rot=${st.rotationUsed} locked=${st.rotationLocked}')
      ..writeln('frame=${st.formatGroup}/${st.formatRaw} planes=${st.planeCount} ${st.width}x${st.height} bytes=${st.bytes}')
      ..writeln('received=${st.framesReceived} processed=${st.framesProcessed} withFace=${st.framesWithFace} '
          'fps=${s.camera.fps.toStringAsFixed(1)} latency=${st.lastLatencyMs}ms convFail=${st.conversionFailures} '
          'detErr=${st.detectorErrors} lastError=${st.lastError}')
      ..writeln('face: n=${st.facesInLastFrame} width=${_f(st.faceWidthRatio)} probL=${_f(st.leftEyeOpen)} '
          'probR=${_f(st.rightEyeOpen)} earL=${_f(st.leftEar, 3)} earR=${_f(st.rightEar, 3)} mar=${_f(st.mar)} '
          'yaw=${_f(st.yaw, 0)} pitch=${_f(st.pitch, 0)} q=${_f(st.quality)}')
      ..writeln('tracker: ${a.tracking.name} eyes=${a.eyesMeasurable} base=${_f(s.tracker.baselineEar, 3)} '
          'ratio=${_f(a.earRatio)} open=${_f(a.openness)}(${a.opennessSource.name}) closure=${a.currentClosureMs}ms '
          'perclos=${_f(a.perclos)} bpm=${_f(a.blinksPerMinute, 0)} long=${a.longClosures}')
      ..writeln('engine: level=${e.level.name} alert=${e.activeAlert.name} reasons=${e.reasons.map((r) => r.name).join(',')} '
          'lastAlert=${s.lastAlertLevel?.name}@${s.lastAlertAt?.toIso8601String()} motion=${e.motion.name} '
          'override=${s.debugTreatAsMoving} gate=${e.gate.name} longWin=${a.longClosuresInWindow} '
          'yawns=${a.yawnsInWindow} nods=${a.nodsInWindow}')
      ..writeln('delivery: overlay=${uiAlertTrace.shown} alarms=${s.alarmsStarted} noReport=${s.alarmsWithoutReport} '
          'last=${s.lastAlarmReport}')
      ..writeln('--- log ---');
    for (final l in diagLog.lines) {
      b.writeln(l);
    }
    return b.toString();
  }
}

class _Steps extends StatelessWidget {
  const _Steps();
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.orange.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.orange.withValues(alpha: 0.4)),
        ),
        child: const Directionality(
          textDirection: TextDirection.rtl,
          child: Text(
            'وضع التشخيص: للاختبار والسيارة متوقفة فقط.\n'
            'أ) زر A (كاميرا بدون رحلة): أغمض عينيك ٣ ثوانٍ مرتين. المتوقع: لا تنبيه، والقرار BLOCKED.\n'
            'ب) زر B (رحلة يدوية): أغمض ٣ ثوانٍ. المتوقع: أحمر إن كانت الحركة غير معروفة، ولا أحمر إن كانت متوقفة بـ GPS.\n'
            'ج) زر C (إنهاء الرحلة) أثناء التنبيه: يجب أن يختفي التنبيه ويتوقف الصوت.\n'
            'د) اضغط زر المشاركة أعلى الشاشة وأرسل التقرير بعد كل خطوة.',
            style: TextStyle(fontSize: 13, height: 1.5),
          ),
        ),
      );
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.rows);
  final String title;
  final List<(String, String, Color?)> rows;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.cyan)),
          const SizedBox(height: 6),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1.5),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (r.$1.isNotEmpty)
                  SizedBox(width: 150, child: Text(r.$1, style: TextStyle(fontSize: 12, color: AppColors.textMuted))),
                Expanded(
                  child: Text(r.$2,
                      style: TextStyle(fontSize: 12, fontFamily: 'monospace', color: r.$3 ?? AppColors.text)),
                ),
              ]),
            ),
        ]),
      );
}


/// Time of the last diagnostic SMS, so repeated taps cannot flood a phone.
DateTime? _lastTestSms;
const _testSmsCooldown = Duration(seconds: 30);

/// Diagnostic build only: sends one test SMS to a contact the user picks,
/// and shows the exact native result (no number or text is logged).
/// With [emergencyText] it sends the real emergency message (same template,
/// language and map link as an emergency, at a sample location) so a long
/// Arabic multi-part message is tested, not only a short one.
/// Use your own second phone, not a friend who has not agreed.
Future<void> _testSms(BuildContext context, {bool emergencyText = false}) async {
  final sc = context.scope;
  final contacts = sc.app.contacts;
  if (contacts.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No emergency contacts.')));
    return;
  }
  final last = _lastTestSms;
  if (last != null && DateTime.now().difference(last) < _testSmsCooldown) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Wait 30 seconds between test messages.')));
    return;
  }
  final picked = await showDialog<int>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text('Send a test ${emergencyText ? 'emergency message' : 'SMS'} to… (use your own second phone)'),
      children: [
        for (var i = 0; i < contacts.length; i++)
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, i), child: Text(contacts[i].name)),
        SimpleDialogOption(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
      ],
    ),
  );
  if (picked == null || !context.mounted) return;
  _lastTestSms = DateTime.now();
  final native = sc.session.native;
  final text = emergencyText
      ? '[TEST] ${sc.emergency.buildMessage(LocationFix(lat: 25.2854, lon: 51.5310, time: DateTime.now(), accuracyM: 10))}'
      : 'SafeDrive AI test message. Please ignore.';
  final tag = emergencyText ? 'test emergency sms' : 'test sms';
  diagLog.add('$tag: sending ${text.length} chars to contact #${picked + 1}');
  final st = await native.sendSms(contacts[picked].phone, text);
  diagLog.add('$tag: ${st.name} (${native.lastSmsResult})');
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('${emergencyText ? 'Test emergency message' : 'Test SMS'}: ${st.name}\n${native.lastSmsResult}')),
  );
}
