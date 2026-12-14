import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/drowsiness/domain/drowsiness_config.dart';
import 'package:safedrive_ai/features/settings/domain/app_settings.dart';

void main() {
  test('round-trips through map', () {
    const s = AppSettings(locale: 'en', sensitivity: Sensitivity.high, crashCountdownSec: 45, emergencyNumber: '112');
    final r = AppSettings.fromMap(s.toMap());
    expect(r.locale, 'en');
    expect(r.sensitivity, Sensitivity.high);
    expect(r.crashCountdownSec, 45);
    expect(r.emergencyNumber, '112');
  });

  test('defaults: Arabic, Qatar emergency number 999', () {
    const s = AppSettings();
    expect(s.locale, 'ar');
    expect(s.emergencyNumber, '999');
  });

  test('tampered / invalid values fall back to safe defaults', () {
    final r = AppSettings.fromMap({
      'locale': 'xx',
      'crashCountdownSec': 1, // too short to cancel safely
      'sosCountdownSec': 999,
      'emergencyNumber': '999; DROP',
      'volume': 50.0,
      'sensitivity': 'insane',
      'retentionDays': -1,
      'soundEnabled': 'yes',
    });
    expect(r.locale, 'ar');
    expect(r.crashCountdownSec, 30);
    expect(r.sosCountdownSec, 5);
    expect(r.emergencyNumber, '999');
    expect(r.volume, 1.0);
    expect(r.sensitivity, Sensitivity.normal);
    expect(r.retentionDays, 90);
    expect(r.soundEnabled, isTrue);
  });

  test('sensitivity presets are ordered', () {
    final lo = DrowsinessConfig.forSensitivity(Sensitivity.low);
    final hi = DrowsinessConfig.forSensitivity(Sensitivity.high);
    expect(hi.earlyClosureMs, lessThan(lo.earlyClosureMs));
    expect(hi.perclosEarly, lessThan(lo.perclosEarly));
  });

  test('1.4.0: ask-on-driving and permissions-intro round-trip, defaults and bad values', () {
    const d = AppSettings();
    expect(d.askOnDriving, isTrue);
    expect(d.permissionsIntroSeen, isFalse);
    final r = AppSettings.fromMap(const AppSettings(askOnDriving: false, permissionsIntroSeen: true).toMap());
    expect(r.askOnDriving, isFalse);
    expect(r.permissionsIntroSeen, isTrue);
    final bad = AppSettings.fromMap({'askOnDriving': 'no', 'permissionsIntroSeen': 1});
    expect(bad.askOnDriving, isTrue);
    expect(bad.permissionsIntroSeen, isFalse);
    // Settings saved by 1.3.x have neither key.
    final old = AppSettings.fromMap({'locale': 'ar'});
    expect(old.askOnDriving, isTrue);
    expect(old.permissionsIntroSeen, isFalse);
  });
}
