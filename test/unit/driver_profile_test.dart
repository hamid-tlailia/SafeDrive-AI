import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/profile/domain/driver_profile.dart';

void main() {
  final now = DateTime(2026, 6, 1);

  test('birth year must be a plausible driving age', () {
    expect(parseBirthYear('1990', now: now), 1990);
    expect(parseBirthYear('2015', now: now), isNull); // 11 years old
    expect(parseBirthYear('1900', now: now), isNull);
    expect(parseBirthYear('19x0', now: now), isNull);
  });

  test('text fields reject control characters and over-long input', () {
    expect(cleanText('  Ali  ', 60), 'Ali');
    expect(cleanText('a\nb', 60), isNull);
    expect(cleanText('x' * 61, 60), isNull);
    expect(cleanText('', 60), '');
  });

  test('round-trip encode/decode', () {
    const p = DriverProfile(name: 'Ali', birthYear: 1990, bloodType: 'O+', vehicle: 'Car', medicalNotes: 'None', shareInSos: true);
    final d = DriverProfile.decode(p.encode())!;
    expect(d.toJson(), p.toJson());
  });

  test('tampered stored values are dropped, invalid name rejects the profile', () {
    final d = DriverProfile.fromJson({'name': 'Ali', 'bloodType': 'Z+', 'birthYear': 1800, 'shareInSos': 'yes'})!;
    expect(d.bloodType, isNull);
    expect(d.birthYear, isNull);
    expect(d.shareInSos, isFalse);
    expect(DriverProfile.fromJson({'name': ''}), isNull);
    expect(DriverProfile.fromJson({'name': 'a\u0000b'}), isNull);
    expect(DriverProfile.decode('not json'), isNull);
  });

  test('SOS line includes only filled fields', () {
    const p = DriverProfile(name: 'Ali', birthYear: 1990, bloodType: 'A-');
    expect(p.sosLine(arabic: false, now: now), 'Driver: Ali | Age: 36 | Blood type: A-');
    expect(const DriverProfile(name: 'علي').sosLine(arabic: true, now: now), 'السائق: علي');
  });
}
