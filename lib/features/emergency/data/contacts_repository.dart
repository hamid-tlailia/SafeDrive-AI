import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/emergency_models.dart';

/// Emergency contacts are personal data of third parties, so they are kept
/// in platform-encrypted storage (Android Keystore / iOS Keychain).
class ContactsRepository {
  ContactsRepository({FlutterSecureStorage? storage}) : _s = storage ?? const FlutterSecureStorage();

  static const _key = 'emergency_contacts_v1';
  static const maxContacts = 5;
  final FlutterSecureStorage _s;
  List<EmergencyContact>? _cache;

  Future<List<EmergencyContact>> load() async {
    if (_cache != null) return List.unmodifiable(_cache!);
    try {
      final raw = await _s.read(key: _key);
      _cache = raw == null ? [] : EmergencyContact.decodeList(raw);
    } catch (_) {
      _cache = [];
    }
    _cache!.sort((a, b) => a.priority.compareTo(b.priority));
    return List.unmodifiable(_cache!);
  }

  Future<void> saveAll(List<EmergencyContact> contacts) async {
    if (contacts.length > maxContacts) {
      throw ArgumentError('max $maxContacts contacts');
    }
    // Re-number priorities 1..n in the given order.
    final normalised = [
      for (var i = 0; i < contacts.length; i++) contacts[i].copyWith(priority: i + 1),
    ];
    await _s.write(key: _key, value: EmergencyContact.encodeList(normalised));
    _cache = normalised;
  }

  Future<void> deleteAll() async {
    await _s.delete(key: _key);
    _cache = [];
  }
}
