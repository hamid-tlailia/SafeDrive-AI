/// User-configurable thresholds for the attention tracker and drowsiness
/// engine. Defaults are conservative starting points drawn from the
/// driver-fatigue literature (PERCLOS ~15% = drowsy, ~30% = severe;
/// eye closure > 1.5–2 s ≈ micro-sleep). They are NOT clinically validated
/// and must be tuned with stationary tests.
class DrowsinessConfig {
  const DrowsinessConfig({
    this.eyeClosedOpenness = 0.35,
    this.blinkMaxMs = 500,
    this.earlyClosureMs = 1000,
    this.criticalClosureMs = 2000,
    this.perclosWindowSec = 60,
    this.perclosEarly = 0.15,
    this.perclosCritical = 0.30,
    this.minValidCoverage = 0.5,
    this.yawnMar = 0.6,
    this.yawnMinMs = 1500,
    this.yawnWindowMin = 5,
    this.yawnsEarly = 3,
    this.nodPitchDeg = 15,
    this.nodMinMs = 300,
    this.nodMaxMs = 2500,
    this.nodWindowMin = 2,
    this.nodsEarly = 2,
    this.nodsCritical = 3,
    this.headDownCriticalMs = 2500,
    this.distractionYawDeg = 35,
    this.distractionMs = 3000,
    this.earlyPersistenceMs = 3000,
    this.earlyCooldownSec = 180,
    this.criticalRepeatSec = 10,
    this.longClosuresEarly = 2,
    this.longClosureWindowMin = 5,
    this.minQuality = 0.4,
    this.trackingLostMs = 2000,
  });

  /// Openness (0..1, relative to the driver's own baseline) below which an
  /// eye counts as closed.
  final double eyeClosedOpenness;
  final int blinkMaxMs;
  final int earlyClosureMs;
  final int criticalClosureMs;
  final int perclosWindowSec;
  final double perclosEarly;
  final double perclosCritical;

  /// Fraction of the PERCLOS window that must contain valid samples before
  /// PERCLOS is reported.
  final double minValidCoverage;
  final double yawnMar;
  final int yawnMinMs;
  final int yawnWindowMin;
  final int yawnsEarly;
  final double nodPitchDeg;
  final int nodMinMs;
  final int nodMaxMs;
  final int nodWindowMin;
  final int nodsEarly;
  final int nodsCritical;
  final int headDownCriticalMs;
  final double distractionYawDeg;
  final int distractionMs;

  /// An early-warning condition must hold this long before alerting.
  final int earlyPersistenceMs;

  /// After an acknowledged early warning, suppress new early warnings.
  final int earlyCooldownSec;

  /// Unacknowledged critical alerts escalate every N seconds.
  final int criticalRepeatSec;

  /// Completed eye closures >= [earlyClosureMs] within
  /// [longClosureWindowMin] minutes needed for an early (fatigue) warning.
  /// A single isolated closure is recorded but does not warn by itself.
  final int longClosuresEarly;
  final int longClosureWindowMin;
  final double minQuality;
  final int trackingLostMs;

  /// Sensitivity presets exposed in Settings. Higher sensitivity = earlier.
  factory DrowsinessConfig.forSensitivity(Sensitivity s) {
    switch (s) {
      case Sensitivity.low:
        return const DrowsinessConfig(
          earlyClosureMs: 1300,
          criticalClosureMs: 2500,
          perclosEarly: 0.20,
          perclosCritical: 0.35,
          yawnsEarly: 4,
          nodsEarly: 3,
          nodsCritical: 4,
          longClosuresEarly: 3,
        );
      case Sensitivity.normal:
        return const DrowsinessConfig();
      case Sensitivity.high:
        return const DrowsinessConfig(
          earlyClosureMs: 800,
          criticalClosureMs: 1600,
          perclosEarly: 0.12,
          perclosCritical: 0.25,
          yawnsEarly: 2,
          nodsEarly: 1,
          nodsCritical: 2,
        );
    }
  }
}

enum Sensitivity { low, normal, high }
