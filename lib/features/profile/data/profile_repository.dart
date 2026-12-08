import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/driver_profile.dart';

/// Personal data: kept in platform-encrypted storage (Android Keystore /
/// iOS Keychain), never sent anywhere except inside an emergency message when
/// the user enabled it.
class ProfileRepository {
  ProfileRepository({FlutterSecureStorage? storage}) : _s = storage ?? const FlutterSecureStorage();

  static const _key = 'driver_profile_v1';
  final FlutterSecureStorage _s;

  /// Returns (loaded, profile). loaded=false means storage could not be read
  /// (do not force onboarding on a read error).
  Future<(bool, DriverProfile?)> load() async {
    try {
      final raw = await _s.read(key: _key);
      return (true, raw == null ? null : DriverProfile.decode(raw));
    } catch (_) {
      return (false, null);
    }
  }

  Future<void> save(DriverProfile p) => _s.write(key: _key, value: p.encode());

  Future<void> delete() => _s.delete(key: _key);
}
