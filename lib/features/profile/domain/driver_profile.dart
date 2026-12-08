import 'dart:convert';

const bloodTypes = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

final _control = RegExp(r'[\x00-\x1F\x7F]');

/// Trims [raw] and rejects control characters or text longer than [max].
/// Empty input returns '' (optional field left blank).
String? cleanText(String raw, int max) {
  final s = raw.trim();
  if (s.length > max || _control.hasMatch(s)) return null;
  return s;
}

/// Valid driving-age year of birth, or null.
int? parseBirthYear(String raw, {DateTime? now}) {
  final y = int.tryParse(raw.trim());
  final year = (now ?? DateTime.now()).year;
  if (y == null || y < year - 110 || y > year - 16) return null;
  return y;
}

/// Basic driver information, entered at first launch and editable. Stored
/// only on the device in encrypted storage. Shared with emergency contacts
/// only if [shareInSos] is enabled by the user.
class DriverProfile {
  const DriverProfile({
    required this.name,
    this.birthYear,
    this.bloodType,
    this.vehicle = '',
    this.medicalNotes = '',
    this.shareInSos = false,
  });

  static const maxName = 60, maxVehicle = 40, maxNotes = 120;

  final String name;
  final int? birthYear;
  final String? bloodType;
  final String vehicle;
  final String medicalNotes;
  final bool shareInSos;

  DriverProfile copyWith({bool? shareInSos}) => DriverProfile(
        name: name,
        birthYear: birthYear,
        bloodType: bloodType,
        vehicle: vehicle,
        medicalNotes: medicalNotes,
        shareInSos: shareInSos ?? this.shareInSos,
      );

  Map<String, Object?> toJson() => {
        'name': name,
        'birthYear': birthYear,
        'bloodType': bloodType,
        'vehicle': vehicle,
        'medicalNotes': medicalNotes,
        'shareInSos': shareInSos,
      };

  /// Defensive parsing: tampered or invalid stored values are dropped; an
  /// invalid name makes the whole profile invalid (null).
  static DriverProfile? fromJson(Object? j) {
    if (j is! Map) return null;
    final name = cleanText('${j['name'] ?? ''}', maxName);
    if (name == null || name.isEmpty) return null;
    final by = j['birthYear'];
    final bt = j['bloodType'];
    return DriverProfile(
      name: name,
      birthYear: by is int ? parseBirthYear('$by') : null,
      bloodType: bt is String && bloodTypes.contains(bt) ? bt : null,
      vehicle: cleanText('${j['vehicle'] ?? ''}', maxVehicle) ?? '',
      medicalNotes: cleanText('${j['medicalNotes'] ?? ''}', maxNotes) ?? '',
      shareInSos: j['shareInSos'] == true,
    );
  }

  String encode() => jsonEncode(toJson());

  static DriverProfile? decode(String raw) {
    try {
      return fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  /// One line appended to emergency messages when [shareInSos] is on.
  String sosLine({required bool arabic, DateTime? now}) {
    final parts = <String>[arabic ? 'السائق: $name' : 'Driver: $name'];
    if (birthYear != null) {
      final age = (now ?? DateTime.now()).year - birthYear!;
      parts.add(arabic ? 'العمر: $age' : 'Age: $age');
    }
    if (bloodType != null) parts.add(arabic ? 'فصيلة الدم: $bloodType' : 'Blood type: $bloodType');
    if (vehicle.isNotEmpty) parts.add(arabic ? 'السيارة: $vehicle' : 'Car: $vehicle');
    if (medicalNotes.isNotEmpty) parts.add(arabic ? 'ملاحظات طبية: $medicalNotes' : 'Medical notes: $medicalNotes');
    return parts.join(' | ');
  }
}
