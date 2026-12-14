import '../../../core/theme/app_theme.dart';
import '../../drowsiness/domain/drowsiness_config.dart';

enum CameraLens { front, back }

/// All user preferences. Immutable; persisted by SettingsRepository.
class AppSettings {
  const AppSettings({
    this.locale = 'ar',
    this.theme = AppThemeVariant.system,
    this.autoDetectDriving = true,
    this.autoStartMonitoring = true,
    this.keepScreenOn = true,
    this.cameraLens = CameraLens.front,
    this.soundEnabled = true,
    this.volume = 0.9,
    this.vibration = true,
    this.sensitivity = Sensitivity.normal,
    this.crashDetection = true,
    this.crashCountdownSec = 30,
    this.sosCountdownSec = 5,
    this.callPrimaryContact = true,
    this.criticalToSos = true,
    this.criticalToSosSec = 30,
    this.emergencyNumber = '999',
    this.emergencyMessage = '',
    this.storeRoute = true,
    this.loadMapTiles = true,
    this.retentionDays = 90,
    this.askOnDriving = true,
    this.permissionsIntroSeen = false,
  });

  final String locale;
  final AppThemeVariant theme;
  final bool autoDetectDriving;
  final bool autoStartMonitoring;
  final bool keepScreenOn;
  final CameraLens cameraLens;
  final bool soundEnabled;
  final double volume;
  final bool vibration;
  final Sensitivity sensitivity;
  final bool crashDetection;
  final int crashCountdownSec;
  final int sosCountdownSec;
  final bool callPrimaryContact;
  final bool criticalToSos;
  final int criticalToSosSec;
  final String emergencyNumber;

  /// Empty = use localised default template.
  final String emergencyMessage;
  final bool storeRoute;
  final bool loadMapTiles;
  final int retentionDays;

  /// When driving is detected and attention monitoring is not running, ask
  /// the driver whether to turn it on (on-screen card when the app is open,
  /// a notification with Yes / Not now buttons otherwise). Off = never ask.
  final bool askOnDriving;

  /// The first-launch permissions list has been shown and closed.
  final bool permissionsIntroSeen;

  DrowsinessConfig get drowsinessConfig => DrowsinessConfig.forSensitivity(sensitivity);

  AppSettings copyWith({
    String? locale,
    AppThemeVariant? theme,
    bool? autoDetectDriving,
    bool? autoStartMonitoring,
    bool? keepScreenOn,
    CameraLens? cameraLens,
    bool? soundEnabled,
    double? volume,
    bool? vibration,
    Sensitivity? sensitivity,
    bool? crashDetection,
    int? crashCountdownSec,
    int? sosCountdownSec,
    bool? callPrimaryContact,
    bool? criticalToSos,
    int? criticalToSosSec,
    String? emergencyNumber,
    String? emergencyMessage,
    bool? storeRoute,
    bool? loadMapTiles,
    int? retentionDays,
    bool? askOnDriving,
    bool? permissionsIntroSeen,
  }) =>
      AppSettings(
        locale: locale ?? this.locale,
        theme: theme ?? this.theme,
        autoDetectDriving: autoDetectDriving ?? this.autoDetectDriving,
        autoStartMonitoring: autoStartMonitoring ?? this.autoStartMonitoring,
        keepScreenOn: keepScreenOn ?? this.keepScreenOn,
        cameraLens: cameraLens ?? this.cameraLens,
        soundEnabled: soundEnabled ?? this.soundEnabled,
        volume: volume ?? this.volume,
        vibration: vibration ?? this.vibration,
        sensitivity: sensitivity ?? this.sensitivity,
        crashDetection: crashDetection ?? this.crashDetection,
        crashCountdownSec: crashCountdownSec ?? this.crashCountdownSec,
        sosCountdownSec: sosCountdownSec ?? this.sosCountdownSec,
        callPrimaryContact: callPrimaryContact ?? this.callPrimaryContact,
        criticalToSos: criticalToSos ?? this.criticalToSos,
        criticalToSosSec: criticalToSosSec ?? this.criticalToSosSec,
        emergencyNumber: emergencyNumber ?? this.emergencyNumber,
        emergencyMessage: emergencyMessage ?? this.emergencyMessage,
        storeRoute: storeRoute ?? this.storeRoute,
        loadMapTiles: loadMapTiles ?? this.loadMapTiles,
        retentionDays: retentionDays ?? this.retentionDays,
        askOnDriving: askOnDriving ?? this.askOnDriving,
        permissionsIntroSeen: permissionsIntroSeen ?? this.permissionsIntroSeen,
      );

  Map<String, Object> toMap() => {
        'locale': locale,
        'theme2': theme.name,
        'autoDetectDriving': autoDetectDriving,
        'autoStartMonitoring': autoStartMonitoring,
        'keepScreenOn': keepScreenOn,
        'cameraLens': cameraLens.name,
        'soundEnabled': soundEnabled,
        'volume': volume,
        'vibration': vibration,
        'sensitivity': sensitivity.name,
        'crashDetection': crashDetection,
        'crashCountdownSec': crashCountdownSec,
        'sosCountdownSec': sosCountdownSec,
        'callPrimaryContact': callPrimaryContact,
        'criticalToSos': criticalToSos,
        'criticalToSosSec': criticalToSosSec,
        'emergencyNumber': emergencyNumber,
        'emergencyMessage': emergencyMessage,
        'storeRoute': storeRoute,
        'loadMapTiles': loadMapTiles,
        'retentionDays': retentionDays,
        'askOnDriving': askOnDriving,
        'permissionsIntroSeen': permissionsIntroSeen,
      };

  /// Defensive parsing: invalid/out-of-range values fall back to defaults.
  factory AppSettings.fromMap(Map<String, Object?> m) {
    const d = AppSettings();
    T pick<T>(String k, T def) {
      final v = m[k];
      return v is T ? v : def;
    }

    int range(String k, int def, int lo, int hi) {
      final v = pick<int>(k, def);
      return v < lo || v > hi ? def : v;
    }

    E en<E extends Enum>(List<E> values, String k, E def) {
      final v = m[k];
      return values.where((e) => e.name == v).firstOrNull ?? def;
    }

    final num = pick<String>('emergencyNumber', d.emergencyNumber);
    final loc = pick<String>('locale', d.locale);
    return AppSettings(
      locale: (loc == 'ar' || loc == 'en') ? loc : d.locale,
      // 'theme2' (v1.2): automatic by default; the old 'theme' key is ignored so
      // existing installs switch to following the phone.
      theme: en(AppThemeVariant.values, 'theme2', d.theme),
      autoDetectDriving: pick('autoDetectDriving', d.autoDetectDriving),
      autoStartMonitoring: pick('autoStartMonitoring', d.autoStartMonitoring),
      keepScreenOn: pick('keepScreenOn', d.keepScreenOn),
      cameraLens: en(CameraLens.values, 'cameraLens', d.cameraLens),
      soundEnabled: pick('soundEnabled', d.soundEnabled),
      volume: pick<double>('volume', d.volume).clamp(0.1, 1.0),
      vibration: pick('vibration', d.vibration),
      sensitivity: en(Sensitivity.values, 'sensitivity', d.sensitivity),
      crashDetection: pick('crashDetection', d.crashDetection),
      crashCountdownSec: range('crashCountdownSec', d.crashCountdownSec, 10, 120),
      sosCountdownSec: range('sosCountdownSec', d.sosCountdownSec, 0, 30),
      callPrimaryContact: pick('callPrimaryContact', d.callPrimaryContact),
      criticalToSos: pick('criticalToSos', d.criticalToSos),
      criticalToSosSec: range('criticalToSosSec', d.criticalToSosSec, 15, 120),
      emergencyNumber: RegExp(r'^[0-9+]{2,15}$').hasMatch(num) ? num : d.emergencyNumber,
      emergencyMessage: pick<String>('emergencyMessage', d.emergencyMessage),
      storeRoute: pick('storeRoute', d.storeRoute),
      loadMapTiles: pick('loadMapTiles', d.loadMapTiles),
      retentionDays: range('retentionDays', d.retentionDays, 7, 3650),
      askOnDriving: pick('askOnDriving', d.askOnDriving),
      permissionsIntroSeen: pick('permissionsIntroSeen', d.permissionsIntroSeen),
    );
  }
}
