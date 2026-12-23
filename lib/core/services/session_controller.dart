import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../features/crash_detection/domain/crash_detector.dart';
import '../../features/driver_monitoring/data/camera_face_analyzer.dart';
import '../../features/driver_monitoring/domain/attention_tracker.dart';
import '../../features/driver_monitoring/domain/face_metrics.dart';
import '../../features/drowsiness/domain/drowsiness_engine.dart';
import '../../features/drowsiness/domain/motion_context.dart';
import '../../features/driving_detection/domain/driving_detector.dart';
import '../../features/emergency/domain/emergency_models.dart';
import '../../features/emergency/domain/emergency_workflow.dart';
import '../../features/settings/domain/app_settings.dart';
import '../../shared/widgets/attention_chart.dart';
import '../../features/trips/data/trip_repository.dart';
import '../../features/trips/domain/trip_models.dart';
import '../diagnostics/diag_log.dart';
import '../platform/native_bridge.dart';
import '../utils/geo.dart';
import 'location_service.dart';
import 'motion_service.dart';

/// Orchestrates a driving session: driving detection, sensors, camera
/// monitoring, drowsiness alerts, crash candidates and trip recording.
/// UI listens to this object; screens contain no business logic.
class SessionController extends ChangeNotifier {
  SessionController({
    required this.native,
    required this.location,
    required this.motion,
    required this.camera,
    required this.trips,
    required this.emergency,
  }) {
    camera.onSample = _onFaceSample;
    motion.onAccel = _onAccel;
    motion.onGyro = (x, y, z, t) => crash.onGyroscope(x, y, z, t);
  }

  final NativeBridge native;
  final LocationService location;
  final MotionService motion;
  final CameraFaceAnalyzer camera;
  final TripRepository trips;
  final EmergencyWorkflow emergency;

  final driving = DrivingDetector();
  final tracker = AttentionTracker();
  final drowsiness = DrowsinessEngine();
  final crash = CrashDetector();

  AppSettings _settings = const AppSettings();
  AppSettings get settings => _settings;

  DrivingStatus drivingStatus = const DrivingStatus(state: DrivingState.idle, confidence: 0, manual: false);
  AttentionSnapshot attention = AttentionSnapshot.initial(DateTime.now());
  DrowsinessState alertState = DrowsinessState.initial;

  /// Vehicle motion from GPS, used to decide whether an eye closure is an
  /// immediate danger. Unknown (no reliable GPS) is treated as moving.
  final motionContext = MotionContextEstimator();

  /// Diagnostic builds only: treat the vehicle as moving so the immediate
  /// (red) alarm can be tested while parked. Has no effect in production.
  bool get debugTreatAsMoving => _debugTreatAsMoving;
  bool _debugTreatAsMoving = false;
  set debugTreatAsMoving(bool v) {
    if (!kDiagnosticsBuild) return;
    _debugTreatAsMoving = v;
    diagLog.add('test override: treat as moving = $v');
    notifyListeners();
  }

  MotionContext currentMotion(DateTime now) =>
      kDiagnosticsBuild && _debugTreatAsMoving ? MotionContext.moving : motionContext.at(now);

  // --- Delivery verification (diagnostics) -------------------------------
  /// Last alert raised by the engine and when.
  DrowsinessLevel? lastAlertLevel;
  DateTime? lastAlertAt;
  String? lastAlertReasons;

  /// Native confirmation of the last alarm start (null = no report received).
  AlarmReport? lastAlarmReport;
  DateTime? lastAlarmAt;
  int alarmsStarted = 0;
  int alarmsWithoutReport = 0;

  Future<void> _startAlarm(String why, {required bool critical, required double volume, int stage = 0,
      required bool vibrate, required bool sound}) async {
    final r = await native.startAlarm(critical: critical, volume: volume, stage: stage, vibrate: vibrate, sound: sound);
    alarmsStarted++;
    lastAlarmAt = DateTime.now();
    lastAlarmReport = r;
    if (r == null) alarmsWithoutReport++;
    diagLog.add('alarm[$why] ${critical ? 'critical' : 'early'} stage=$stage -> ${r ?? 'NO NATIVE REPORT'}');
    notifyListeners();
  }

  /// Developer diagnostics: play the alarm without a detection.
  Future<void> debugTestAlarm({required bool critical}) => _startAlarm('test',
      critical: critical, volume: _settings.volume, vibrate: _settings.vibration, sound: true);

  Future<void> debugStopAlarm() => native.stopAlarm();
  DeviceStatus device = const DeviceStatus();
  bool gpsAvailable = false;
  bool monitoringRequested = false;

  /// Live chart: eye openness over the last 60 s (NaN = not tracking).
  final liveChart = <ChartPoint>[];

  Trip? currentTrip;
  CrashAssessment? lastCrash;

  StreamSubscription<SpeedReading>? _gpsSub;
  StreamSubscription<ActivityReading>? _actSub;
  Timer? _tick;
  Timer? _statusTimer;
  DateTime? _lastSampleSaved;
  DateTime? _lastChartPoint;
  RoutePoint? _lastRoute;
  SpeedReading? _lastGps;
  // Diagnostics: last speed reading (any accuracy) and eye-closure tracking.
  double? _lastSpeedMps;
  double? _lastSpeedAccMps;
  int _prevClosureMs = 0;
  DrowsinessLevel _closurePeak = DrowsinessLevel.normal;
  int _sessionMaxClosureMs = 0;
  double _distance = 0;
  double _maxSpeed = 0;
  double _speedSum = 0;
  int _speedCount = 0;
  double _attSum = 0;
  int _attCount = 0;
  double? _attMin;
  bool _wasTracking = false;
  DateTime? _criticalSince;
  bool _sensorsOn = false;
  DateTime? _lastVehicleActivityAt;

  /// Last activity-recognition reading (diagnostics).
  ActivityReading? lastActivity;

  /// Auto-detection idle this long without "in vehicle" activity: GPS and
  /// motion sensors are switched off again (they restart on the next
  /// in-vehicle reading).
  static const sensorIdleOff = Duration(minutes: 5);

  bool get isSessionActive => drivingStatus.isDriving;

  /// Driving was detected automatically while attention monitoring is off
  /// and the driver allowed the question: the app shows "Turn on tracking?"
  /// on screen. Cleared when answered, when monitoring starts or the session
  /// ends.
  bool drivePromptPending = false;

  /// Driver answered "Yes" to the on-screen question.
  Future<void> acceptDrivePrompt() async {
    drivePromptPending = false;
    diagLog.add('drive prompt: yes');
    if (!isSessionActive) await startManualSession();
    if (!isMonitoring) await startMonitoring();
    notifyListeners();
  }

  /// Driver answered "Not now": not asked again during this trip.
  void dismissDrivePrompt() {
    drivePromptPending = false;
    diagLog.add('drive prompt: not now');
    notifyListeners();
  }
  bool get sensorsOn => _sensorsOn;

  /// Human-readable alert authorization decision (diagnostics).
  String get alertDecision => switch (alertState.gate) {
        AlertGate.noSession => 'BLOCKED: no driving session',
        AlertGate.trackingUnavailable => 'BLOCKED: tracking unavailable (never treated as drowsiness)',
        AlertGate.authorized => switch (alertState.motion) {
            MotionContext.stationary => 'AUTHORIZED (stopped: orange evidence only, no red for closure/head-down)',
            MotionContext.moving => 'AUTHORIZED (moving: red for closure >= 2 s)',
            MotionContext.unknown => 'AUTHORIZED (motion unknown in session: fail-safe red for closure >= 2 s)',
          },
      };
  bool get isMonitoring => camera.state == CameraState.running || _bgCamera;

  /// True while the native background camera (no preview) supplies the face
  /// samples because the app is not on screen.
  bool _bgCamera = false;
  StreamSubscription<Map<Object?, Object?>>? _bgSub;
  int _bgFrames = 0;

  // ---------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------

  Future<void> init(AppSettings s) async {
    // Button on the small alert window shown over other apps.
    native.setAlertAckHandler(() {
      if (alertState.activeAlert != DrowsinessLevel.normal) {
        diagLog.add('alert acknowledged from background window');
        acknowledgeAlert();
      }
    });
    applySettings(s);
    await trips.closeDanglingTrips();
    await trips.purgeOlderThan(s.retentionDays);
    _statusTimer = Timer.periodic(const Duration(seconds: 30), (_) => _refreshDevice());
    unawaited(_refreshDevice());
    if (s.autoDetectDriving) await enableAutoDetection(true);
  }

  bool? _askPushed;

  void applySettings(AppSettings s) {
    _settings = s;
    if (_askPushed != s.askOnDriving) {
      _askPushed = s.askOnDriving;
      unawaited(native.setAskOnDriving(s.askOnDriving));
    }
    if (!s.askOnDriving) drivePromptPending = false;
    tracker.config = s.drowsinessConfig;
    drowsiness.config = s.drowsinessConfig;
    notifyListeners();
  }

  /// Whether this phone can send the emergency SMS automatically right now
  /// (telephony present and SEND_SMS granted). Null until first checked.
  bool? smsReady;

  Future<void> _refreshDevice() async {
    device = await native.deviceStatus();
    // Hot phone: analyse fewer camera frames (heat comes mostly from the
    // camera + face detection). Alerts keep working at the lower rate.
    camera.thermalStatus = device.thermal;
    final caps = await native.capabilities();
    smsReady = caps.canSendSms;
    notifyListeners();
  }

  /// Re-checks SMS readiness now (e.g. after the user granted permission).
  Future<void> refreshReadiness() => _refreshDevice();

  /// Auto-detection: OS activity recognition (low power). GPS/sensors run
  /// only while a candidate trip or session exists.
  Future<void> enableAutoDetection(bool on) async {
    await native.setActivityRecognition(on);
    await _actSub?.cancel();
    _actSub = null;
    if (on) {
      _actSub = native.activityStream().listen((a) {
        driving.onActivity(a.type, a.confidence, a.time);
        lastActivity = a;
        if (a.type == ActivityType.inVehicle && a.confidence >= 50) {
          _lastVehicleActivityAt = a.time;
          _ensureSensors();
        }
        _evaluate();
      }, onError: (Object _) {});
    }
  }

  Future<void> _ensureSensors() async {
    if (_sensorsOn) return;
    _sensorsOn = true;
    // A GPS or sensor failure must never prevent a (manual) session: the
    // session runs with motion "unknown" and the UI shows GPS unavailable.
    try {
      gpsAvailable = await location.start();
      _gpsSub ??= location.readings.listen(_onGps, onError: (Object e) {
        gpsAvailable = false;
        diagLog.add('gps error: $e');
      });
    } catch (e) {
      gpsAvailable = false;
      diagLog.add('gps start failed: $e');
    }
    try {
      motion.start(fast: isSessionActive);
    } catch (e) {
      diagLog.add('motion sensors failed: $e');
    }
    _tick ??= Timer.periodic(const Duration(seconds: 1), (_) => _evaluate());
    notifyListeners();
  }

  Future<void> _stopSensors() async {
    _sensorsOn = false;
    await _gpsSub?.cancel();
    _gpsSub = null;
    await location.stop();
    await motion.stop();
    _tick?.cancel();
    _tick = null;
    gpsAvailable = false;
  }

  // ---------------------------------------------------------------------
  // Manual controls
  // ---------------------------------------------------------------------

  Future<void> startManualSession() async {
    await _ensureSensors();
    final st = driving.startManual(DateTime.now());
    await _handleDriving(st);
  }

  Future<void> stopSession() async {
    final st = driving.stopManual(DateTime.now());
    await _handleDriving(st);
  }

  /// Turns on the camera for the active session (user-initiated or via
  /// auto-start setting while the app is in the foreground).
  Future<void> startMonitoring() async {
    monitoringRequested = true;
    drivePromptPending = false;
    tracker.reset();
    drowsiness.reset();
    liveChart.clear();
    await camera.start(_settings.cameraLens);
    if (camera.state == CameraState.running) {
      await native.startForegroundService(camera: true);
      if (_settings.keepScreenOn) await native.setKeepScreenOn(true);
    }
    notifyListeners();
  }

  Future<void> stopMonitoring() async {
    monitoringRequested = false;
    await _stopBackgroundCamera();
    await camera.stop();
    await native.setKeepScreenOn(false);
    attention = AttentionSnapshot.initial(DateTime.now());
    await _clearAlerts('monitoring stopped');
    if (isSessionActive) await native.startForegroundService(camera: false);
    notifyListeners();
  }

  /// Clears every drowsiness alert: engine state (persistence, cooldowns,
  /// escalation), the UI alert state, the critical-to-SOS timer and the
  /// native alarm. A running emergency countdown is NOT cancelled here: it has
  /// its own "I'm OK" control and may concern an unresponsive driver.
  Future<void> _clearAlerts(String why) async {
    final hadAlert = alertState.activeAlert != DrowsinessLevel.normal;
    drowsiness.reset();
    alertState = DrowsinessState.initial;
    _criticalSince = null;
    _syncAlertOverlay();
    await native.stopAlarm();
    if (hadAlert) diagLog.add('alerts cleared ($why)');
  }

  /// Diagnostic builds only: run the camera and tracker WITHOUT a driving
  /// session, to verify on the device that no drowsiness alarm is raised
  /// outside a session. No effect in production builds.
  Future<void> debugStartCameraWithoutSession() async {
    if (!kDiagnosticsBuild) return;
    diagLog.add('test: camera without session (alerts must stay blocked)');
    monitoringRequested = true;
    tracker.reset();
    drowsiness.reset();
    liveChart.clear();
    await camera.start(_settings.cameraLens);
    notifyListeners();
  }

  /// App moved to background/foreground (camera is released in background
  /// unless the OS keeps it alive via the camera foreground service).
  /// Leaving the app with monitoring on: the in-app camera cannot keep
  /// running (its preview needs the screen), so hand over to the native
  /// background camera, which feeds the same tracker and alert rules.
  Future<void> onAppPaused() async {
    if (!monitoringRequested || camera.state != CameraState.running || _bgCamera) return;
    await camera.stop();
    _bgFrames = 0;
    _bgSub = native.backgroundFaces().listen((e) {
      final sample = faceSampleFromEvent(e);
      if (sample == null) return;
      _bgFrames++;
      _onFaceSample(sample);
    });
    final r = await native.startBackgroundCamera(front: _settings.cameraLens == CameraLens.front);
    _bgCamera = r == 'ok';
    diagLog.add('app background: background camera ${r ?? 'unavailable'}');
    if (!_bgCamera) {
      await _bgSub?.cancel();
      _bgSub = null;
    }
    notifyListeners();
  }

  Future<void> _stopBackgroundCamera() async {
    if (!_bgCamera && _bgSub == null) return;
    _bgCamera = false;
    await native.stopBackgroundCamera();
    await _bgSub?.cancel();
    _bgSub = null;
    diagLog.add('background camera stopped: frames analysed=$_bgFrames');
  }

  Future<void> onAppResumed() async {
    // Back on screen: the in-app camera takes over again (restarted below).
    await _stopBackgroundCamera();
    final action = await native.consumeLaunchAction();
    if (action == 'start_monitoring') {
      drivePromptPending = false;
      if (!isSessionActive) await startManualSession();
      if (!isMonitoring) await startMonitoring();
    }
    if (monitoringRequested && camera.state != CameraState.running && camera.state != CameraState.starting) {
      await camera.start(_settings.cameraLens);
    }
    unawaited(_refreshDevice());
  }

  // ---------------------------------------------------------------------
  // Inputs
  // ---------------------------------------------------------------------

  void _onGps(SpeedReading r) {
    _lastSpeedMps = r.speedMps;
    _lastSpeedAccMps = r.speedAccuracyMps;
    motionContext.onSpeed(r.speedMps, r.speedAccuracyMps, r.time);
    driving.onSpeed(r.speedMps, r.speedAccuracyMps, r.time);
    crash.onSpeed(r.speedMps, r.time);
    gpsAvailable = true;
    final trip = currentTrip;
    if (trip != null && (r.accuracyM ?? 100) <= 50) {
      if (_lastGps != null) {
        final d = haversineMeters(_lastGps!.lat, _lastGps!.lon, r.lat, r.lon);
        // Ignore GPS jitter while stationary and implausible jumps.
        if (d > 3 && d < 500) _distance += d;
      }
      _lastGps = r;
      final kmh = mpsToKmh(r.speedMps);
      if (r.speedMps >= 0) {
        _maxSpeed = kmh > _maxSpeed ? kmh : _maxSpeed;
        if (kmh > 3) {
          _speedSum += kmh;
          _speedCount++;
        }
      }
      if (_settings.storeRoute && trip.id != null &&
          (_lastRoute == null ||
              r.time.difference(_lastRoute!.time).inSeconds >= 10 ||
              haversineMeters(_lastRoute!.lat, _lastRoute!.lon, r.lat, r.lon) > 50)) {
        _lastRoute = RoutePoint(r.time, r.lat, r.lon);
        unawaited(trips.addRoutePoint(trip.id!, _lastRoute!));
      }
    }
  }

  /// Diagnostics: one log line per eye closure of 0.7 s or more, with the
  /// alert decision at that moment, so a report proves what happened to each
  /// closure (blocked without a trip, counted, orange, red).
  void _logClosure(MotionContext motion) {
    final ms = attention.currentClosureMs;
    if (ms > 0) {
      if (alertState.level.index > _closurePeak.index) _closurePeak = alertState.level;
    } else if (_prevClosureMs >= 700) {
      final secs = (_prevClosureMs / 1000).toStringAsFixed(1);
      if (isSessionActive) {
        _sessionMaxClosureMs = _prevClosureMs > _sessionMaxClosureMs ? _prevClosureMs : _sessionMaxClosureMs;
      }
      diagLog.add('eyes closed ${secs}s: gate=${alertState.gate.name} motion=${motion.name} '
          'peak=${_closurePeak.name} long(5min)=${attention.longClosuresInWindow} '
          'tracking=${attention.tracking.name}');
    }
    if (ms == 0) _closurePeak = DrowsinessLevel.normal;
    _prevClosureMs = ms;
  }

  void _onAccel(double x, double y, double z, DateTime t) {
    if (_settings.crashDetection && isSessionActive) crash.onAccelerometer(x, y, z, t);
  }

  void _onFaceSample(FaceSample sample) {
    final prevTracking = attention.tracking;
    attention = tracker.add(sample);
    final prev = alertState;
    final now = attention.time;
    final motion = currentMotion(now);
    // Alerts are authorized only during a confirmed driving session. Face
    // tracking itself keeps running for the monitoring screen.
    alertState = drowsiness.update(attention, motion: motion, sessionActive: isSessionActive);
    _syncAlertOverlay();
    if (motion != prev.motion) {
      final v = _lastSpeedMps;
      final acc = _lastSpeedAccMps;
      diagLog.add('motion: ${prev.motion.name} -> ${motion.name} '
          '(last gps ${v == null ? '-' : '${mpsToKmh(v).toStringAsFixed(1)}km/h'} '
          'acc=${acc == null ? '-' : '${acc.toStringAsFixed(1)}m/s'})');
    }
    _logClosure(motion);
    if (alertState.gate != prev.gate) diagLog.add('alert gate: ${prev.gate.name} -> ${alertState.gate.name}');
    if (attention.tracking != prevTracking) diagLog.add('tracker: ${prevTracking.name} -> ${attention.tracking.name}');
    if (alertState.level != prev.level) {
      diagLog.add('engine: level ${prev.level.name} -> ${alertState.level.name} '
          'closure=${attention.currentClosureMs}ms openness=${attention.openness?.toStringAsFixed(2) ?? '-'}');
    }

    if (_lastChartPoint == null || now.difference(_lastChartPoint!).inMilliseconds >= 500) {
      _lastChartPoint = now;
      liveChart.add(ChartPoint(now, attention.isTracking && attention.openness != null ? attention.openness! : double.nan));
      liveChart.removeWhere((p) => now.difference(p.time).inSeconds > 60);
    }

    if (attention.isTracking) {
      _wasTracking = true;
    } else if (_wasTracking && currentTrip?.id != null) {
      _wasTracking = false;
      unawaited(trips.addEvent(TripEvent(tripId: currentTrip!.id!, time: now, type: TripEventType.trackingLost)));
    }

    _handleAlerts(prev, alertState, now);
    notifyListeners();
  }

  // ---------------------------------------------------------------------
  // Evaluation
  // ---------------------------------------------------------------------

  void _evaluate() {
    final now = DateTime.now();
    driving.onVibration(motion.vibrationStdDev, now);
    final st = driving.tick(now);
    unawaited(_handleDriving(st));
    if (_settings.autoDetectDriving && _sensorsOn && !isSessionActive &&
        (st.state == DrivingState.idle || st.state == DrivingState.ended) &&
        (_lastVehicleActivityAt == null || now.difference(_lastVehicleActivityAt!) >= sensorIdleOff)) {
      diagLog.add(_lastVehicleActivityAt == null
          ? 'sensors off: GPS stopped (no vehicle activity reported)'
          : 'sensors off: no vehicle activity for ${sensorIdleOff.inMinutes} min');
      unawaited(_stopSensors());
    }

    final c = crash.tick(now);
    if (c != null) unawaited(_handleCrash(c));

    // Critical alert ignored for too long → emergency workflow.
    if (_criticalSince != null && _settings.criticalToSos && !emergency.isActive &&
        now.difference(_criticalSince!).inSeconds >= _settings.criticalToSosSec) {
      _criticalSince = null;
      emergency.startCountdown(EmergencyTrigger.critical);
    }

    _recordSample(now);
  }

  Future<void> _handleDriving(DrivingStatus st) async {
    final prevState = drivingStatus.state;
    drivingStatus = st;
    if (prevState != st.state) {
      diagLog.add('driving: ${prevState.name} -> ${st.state.name} evidence=${st.evidence.name} '
          'progress=${(st.progress * 100).round()}% conf=${st.confidence.toStringAsFixed(2)}');
    }
    if (st.event == DrivingEvent.started) {
      // New session: fatigue evidence starts from zero. Nothing observed
      // while parked or in a previous trip can contribute to an alert.
      tracker.resetEvidence();
      await _clearAlerts('session started');
      diagLog.add('session started (${st.manual ? 'manual' : 'automatic'}), evidence reset');
      _sessionMaxClosureMs = 0;
      await _startTrip(st.manual);
      await native.setSessionActive(true);
      await native.startForegroundService(camera: isMonitoring);
      // Full sensor rate only inside a session (crash detection).
      motion.setFastRate(true);
      if (_settings.autoStartMonitoring && !isMonitoring) {
        // Camera can only start while the app is visible; if it is not,
        // the native side shows the driving notification instead.
        await startMonitoring();
      } else if (!st.manual && _settings.askOnDriving && !isMonitoring) {
        drivePromptPending = true;
        diagLog.add('drive prompt: asking to turn on tracking');
      }
    } else if (st.event == DrivingEvent.ended) {
      diagLog.add('session ended: long closures=${attention.longClosures} '
          'max closure=${(_sessionMaxClosureMs / 1000).toStringAsFixed(1)}s '
          'blinks/min=${attention.blinksPerMinute?.toStringAsFixed(1) ?? '-'} '
          'perclos=${attention.perclos == null ? '-' : '${(attention.perclos! * 100).toStringAsFixed(0)}%'}');
      await _clearAlerts('session ended');
      drivePromptPending = false;
      motion.setFastRate(false);
      tracker.resetEvidence();
      await _endTrip();
      await stopMonitoring();
      await native.setSessionActive(false);
      await native.stopForegroundService();
      if (!_settings.autoDetectDriving) await _stopSensors();
    } else if (prevState != st.state &&
        (st.state == DrivingState.idle || st.state == DrivingState.ended) &&
        !_settings.autoDetectDriving) {
      await _stopSensors();
    }
    notifyListeners();
  }

  void _handleAlerts(DrowsinessState prev, DrowsinessState cur, DateTime now) {
    final tripId = currentTrip?.id;
    if (cur.newAlert) {
      final critical = cur.activeAlert == DrowsinessLevel.critical;
      if (critical) _criticalSince = now;
      lastAlertLevel = cur.activeAlert;
      lastAlertAt = now;
      lastAlertReasons = cur.reasons.map((r) => r.name).join(',');
      diagLog.add('engine: ALERT ${cur.activeAlert.name} reasons=$lastAlertReasons');
      unawaited(_startAlarm('drowsiness',
        critical: critical,
        volume: _settings.volume,
        stage: cur.escalationStage,
        vibrate: _settings.vibration,
        sound: _settings.soundEnabled,
      ));
      if (tripId != null) {
        unawaited(trips.addEvent(TripEvent(
          tripId: tripId,
          time: now,
          type: critical ? TripEventType.critical : TripEventType.early,
          detail: cur.reasons.map((r) => r.name).join(','),
        )));
        final t = currentTrip!;
        currentTrip = critical
            ? t.copyWith(criticalWarnings: t.criticalWarnings + 1)
            : t.copyWith(earlyWarnings: t.earlyWarnings + 1);
      }
    } else if (cur.escalated) {
      unawaited(_startAlarm('escalation',
        critical: true,
        volume: (_settings.volume + 0.1 * cur.escalationStage).clamp(0.0, 1.0),
        stage: cur.escalationStage,
        vibrate: _settings.vibration,
        sound: true, // escalated critical alarms always sound
      ));
    } else if (prev.activeAlert != DrowsinessLevel.normal && cur.activeAlert == DrowsinessLevel.normal) {
      unawaited(native.stopAlarm());
      _criticalSince = null;
    }
  }

  int _overlayLevel = 0;

  /// Keeps the native background alert window in step with [alertState]
  /// (shown only while the app is not on screen; native decides).
  void _syncAlertOverlay() {
    final level = switch (alertState.activeAlert) {
      DrowsinessLevel.critical => 2,
      DrowsinessLevel.early => 1,
      _ => 0,
    };
    if (level == _overlayLevel) return;
    _overlayLevel = level;
    unawaited(native.setAlertOverlay(level));
  }

  /// Driver acknowledged the drowsiness alert on screen.
  void acknowledgeAlert() {
    drowsiness.acknowledge(DateTime.now());
    alertState = drowsiness.state;
    _criticalSince = null;
    _syncAlertOverlay();
    unawaited(native.stopAlarm());
    notifyListeners();
  }

  Future<void> _handleCrash(CrashAssessment a) async {
    lastCrash = a;
    final tripId = currentTrip?.id;
    if (tripId != null) {
      await trips.addEvent(TripEvent(
        tripId: tripId,
        time: a.time,
        type: a.confirmed ? TripEventType.crashCandidate : TripEventType.crashRejected,
        detail: 'conf=${a.confidence.toStringAsFixed(2)};g=${a.peakG.toStringAsFixed(1)};'
            'reject=${a.rejectedReason ?? '-'}',
      ));
      if (a.confirmed) currentTrip = currentTrip!.copyWith(crashCandidates: currentTrip!.crashCandidates + 1);
    }
    if (a.confirmed && !emergency.isActive) {
      unawaited(_startAlarm('crash', critical: true, volume: 1, vibrate: true, sound: true));
      emergency.startCountdown(EmergencyTrigger.crash);
    }
    notifyListeners();
  }

  /// Called when an emergency workflow finishes (for trip statistics).
  void onEmergencyFinished(EmergencySummary s) {
    unawaited(native.stopAlarm());
    final tripId = currentTrip?.id;
    if (tripId != null && !s.cancelledByUser) {
      unawaited(trips.addEvent(TripEvent(tripId: tripId, time: s.startedAt, type: TripEventType.emergency, detail: s.trigger.name)));
      currentTrip = currentTrip!.copyWith(emergencies: currentTrip!.emergencies + 1);
    }
  }

  // ---------------------------------------------------------------------
  // Trip recording
  // ---------------------------------------------------------------------

  Future<void> _startTrip(bool manual) async {
    _distance = 0;
    _maxSpeed = 0;
    _speedSum = 0;
    _speedCount = 0;
    _attSum = 0;
    _attCount = 0;
    _attMin = null;
    _lastGps = null;
    _lastRoute = null;
    _lastSampleSaved = null;
    final t = Trip(start: DateTime.now(), manual: manual);
    final id = await trips.insertTrip(t);
    currentTrip = t.copyWith(id: id);
  }

  void _recordSample(DateTime now) {
    final trip = currentTrip;
    if (trip?.id == null) return;
    if (_lastSampleSaved != null && now.difference(_lastSampleSaved!).inSeconds < 15) return;
    _lastSampleSaved = now;
    final att = isMonitoring && attention.isTracking ? attention.attentionScore?.toDouble() : null;
    if (att != null) {
      _attSum += att;
      _attCount++;
      _attMin = _attMin == null || att < _attMin! ? att : _attMin;
    }
    final speed = location.hasFix ? mpsToKmh(location.last!.speedMps) : null;
    unawaited(trips.addSample(trip!.id!, TripSample(time: now, attention: att, speedKmh: speed)));
    currentTrip = _withStats(trip);
    unawaited(trips.updateTrip(currentTrip!));
  }

  Trip _withStats(Trip t, {DateTime? end}) => Trip(
        id: t.id,
        start: t.start,
        end: end,
        distanceM: _distance,
        avgSpeedKmh: _speedCount > 0 ? _speedSum / _speedCount : null,
        maxSpeedKmh: _maxSpeed > 0 ? _maxSpeed : null,
        avgAttention: _attCount > 0 ? _attSum / _attCount : null,
        minAttention: _attMin,
        earlyWarnings: t.earlyWarnings,
        criticalWarnings: t.criticalWarnings,
        crashCandidates: t.crashCandidates,
        emergencies: t.emergencies,
        manual: t.manual,
      );

  Future<void> _endTrip() async {
    final t = currentTrip;
    if (t?.id == null) return;
    _lastSampleSaved = null;
    _recordSample(DateTime.now());
    final done = _withStats(currentTrip!, end: DateTime.now());
    await trips.updateTrip(done);
    currentTrip = null;
  }

  /// Test hook: applies a driving status through the real session start/end
  /// handling (evidence reset, alert clearing, trip recording), without
  /// starting GPS or motion sensors.
  @visibleForTesting
  Future<void> debugApplyDriving(DrivingStatus st) => _handleDriving(st);

  /// Test/screenshot hook to publish externally-set state.
  @visibleForTesting
  void debugNotify() => notifyListeners();

  @override
  void dispose() {
    _tick?.cancel();
    _statusTimer?.cancel();
    _gpsSub?.cancel();
    _actSub?.cancel();
    super.dispose();
  }
}
