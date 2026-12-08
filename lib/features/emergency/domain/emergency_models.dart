import 'dart:convert';

class EmergencyContact {
  const EmergencyContact({
    required this.id,
    required this.name,
    required this.phone,
    required this.priority,
    this.relation = '',
  });

  final String id;
  final String name;

  /// Normalised E.164-ish number (digits, optional leading '+').
  final String phone;

  /// 1 = highest priority (called first).
  final int priority;
  final String relation;

  EmergencyContact copyWith({String? name, String? phone, int? priority, String? relation}) =>
      EmergencyContact(
        id: id,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        priority: priority ?? this.priority,
        relation: relation ?? this.relation,
      );

  Map<String, Object?> toJson() =>
      {'id': id, 'name': name, 'phone': phone, 'priority': priority, 'relation': relation};

  factory EmergencyContact.fromJson(Map<String, Object?> j) => EmergencyContact(
        id: j['id'] as String,
        name: j['name'] as String,
        phone: j['phone'] as String,
        priority: (j['priority'] as num).toInt(),
        relation: (j['relation'] as String?) ?? '',
      );

  static String encodeList(List<EmergencyContact> l) => jsonEncode(l.map((c) => c.toJson()).toList());
  static List<EmergencyContact> decodeList(String s) => (jsonDecode(s) as List)
      .map((e) => EmergencyContact.fromJson((e as Map).cast<String, Object?>()))
      .toList();
}

/// Validation helpers. Returns the normalised phone or null if invalid.
String? normalisePhone(String raw) {
  final s = raw.trim().replaceAll(RegExp(r'[\s\-().]'), '');
  if (!RegExp(r'^\+?[0-9]{3,15}$').hasMatch(s)) return null;
  return s;
}

/// Cleans a number taken from the address book before it is shown in the
/// form: Arabic-Indic / Persian digits to Western, separators removed and an
/// international "00" prefix turned into "+". The result is still validated by
/// [normalisePhone] when the contact is saved.
String cleanPickedPhone(String raw) {
  final b = StringBuffer();
  for (final r in raw.runes) {
    if (r >= 0x0660 && r <= 0x0669) {
      b.writeCharCode(0x30 + r - 0x0660);
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      b.writeCharCode(0x30 + r - 0x06F0);
    } else if ((r >= 0x30 && r <= 0x39) || r == 0x2B) {
      b.writeCharCode(r);
    }
  }
  var s = b.toString();
  if (s.startsWith('00')) s = '+${s.substring(2)}';
  if (s.lastIndexOf('+') > 0) s = s.replaceAll('+', '');
  return s;
}

String? validateName(String raw) {
  final s = raw.trim();
  if (s.isEmpty || s.length > 60) return null;
  // Disallow control characters.
  if (RegExp(r'[\x00-\x1F\x7F]').hasMatch(s)) return null;
  return s;
}

/// Masks a phone number for display in logs / history: +974****5678.
String maskPhone(String p) => p.length <= 4 ? '****' : '${p.substring(0, p.length > 7 ? 4 : 1)}****${p.substring(p.length - 4)}';

enum ActionStatus {
  pending,
  inProgress,

  /// Confirmed by the OS (SMS: radio accepted the message; call: dial started).
  success,
  failed,

  /// Platform cannot do it automatically (e.g. iOS) or permission denied.
  unavailable,

  /// Handed to a system UI that needs the user to finish (compose / dialer).
  needsUser,
  skipped,
}

class LocationFix {
  const LocationFix({
    required this.lat,
    required this.lon,
    required this.time,
    this.accuracyM,
    this.lastKnown = false,
  });

  final double lat;
  final double lon;
  final DateTime time;
  final double? accuracyM;

  /// True when this is a cached last-known position, not a fresh fix.
  final bool lastKnown;
}

enum EmergencyTrigger { manualSos, crash, critical }

class ContactResult {
  const ContactResult({required this.contact, this.sms = ActionStatus.pending, this.call = ActionStatus.skipped, this.error});
  final EmergencyContact contact;
  final ActionStatus sms;
  final ActionStatus call;
  final String? error;

  ContactResult copyWith({ActionStatus? sms, ActionStatus? call, String? error}) =>
      ContactResult(contact: contact, sms: sms ?? this.sms, call: call ?? this.call, error: error ?? this.error);
}
