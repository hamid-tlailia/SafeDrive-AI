class Trip {
  const Trip({
    this.id,
    required this.start,
    this.end,
    this.distanceM = 0,
    this.avgSpeedKmh,
    this.maxSpeedKmh,
    this.avgAttention,
    this.minAttention,
    this.earlyWarnings = 0,
    this.criticalWarnings = 0,
    this.crashCandidates = 0,
    this.emergencies = 0,
    this.manual = false,
  });

  final int? id;
  final DateTime start;
  final DateTime? end;
  final double distanceM;
  final double? avgSpeedKmh;
  final double? maxSpeedKmh;

  /// Average attention score (0..100) over measured samples; null if the
  /// camera never produced valid tracking during the trip.
  final double? avgAttention;
  final double? minAttention;
  final int earlyWarnings;
  final int criticalWarnings;
  final int crashCandidates;
  final int emergencies;
  final bool manual;

  Duration get duration => (end ?? DateTime.now()).difference(start);
  bool get inProgress => end == null;

  Trip copyWith({
    int? id,
    DateTime? end,
    double? distanceM,
    double? avgSpeedKmh,
    double? maxSpeedKmh,
    double? avgAttention,
    double? minAttention,
    int? earlyWarnings,
    int? criticalWarnings,
    int? crashCandidates,
    int? emergencies,
  }) =>
      Trip(
        id: id ?? this.id,
        start: start,
        end: end ?? this.end,
        distanceM: distanceM ?? this.distanceM,
        avgSpeedKmh: avgSpeedKmh ?? this.avgSpeedKmh,
        maxSpeedKmh: maxSpeedKmh ?? this.maxSpeedKmh,
        avgAttention: avgAttention ?? this.avgAttention,
        minAttention: minAttention ?? this.minAttention,
        earlyWarnings: earlyWarnings ?? this.earlyWarnings,
        criticalWarnings: criticalWarnings ?? this.criticalWarnings,
        crashCandidates: crashCandidates ?? this.crashCandidates,
        emergencies: emergencies ?? this.emergencies,
        manual: manual,
      );

  Map<String, Object?> toRow() => {
        if (id != null) 'id': id,
        'start_ms': start.millisecondsSinceEpoch,
        'end_ms': end?.millisecondsSinceEpoch,
        'distance_m': distanceM,
        'avg_speed': avgSpeedKmh,
        'max_speed': maxSpeedKmh,
        'avg_attention': avgAttention,
        'min_attention': minAttention,
        'early': earlyWarnings,
        'critical': criticalWarnings,
        'crash': crashCandidates,
        'emergency': emergencies,
        'manual': manual ? 1 : 0,
      };

  factory Trip.fromRow(Map<String, Object?> r) => Trip(
        id: r['id'] as int,
        start: DateTime.fromMillisecondsSinceEpoch(r['start_ms'] as int),
        end: r['end_ms'] == null ? null : DateTime.fromMillisecondsSinceEpoch(r['end_ms'] as int),
        distanceM: (r['distance_m'] as num?)?.toDouble() ?? 0,
        avgSpeedKmh: (r['avg_speed'] as num?)?.toDouble(),
        maxSpeedKmh: (r['max_speed'] as num?)?.toDouble(),
        avgAttention: (r['avg_attention'] as num?)?.toDouble(),
        minAttention: (r['min_attention'] as num?)?.toDouble(),
        earlyWarnings: (r['early'] as int?) ?? 0,
        criticalWarnings: (r['critical'] as int?) ?? 0,
        crashCandidates: (r['crash'] as int?) ?? 0,
        emergencies: (r['emergency'] as int?) ?? 0,
        manual: r['manual'] == 1,
      );
}

enum TripEventType { early, critical, crashCandidate, crashRejected, emergency, trackingLost }

class TripEvent {
  const TripEvent({this.id, required this.tripId, required this.time, required this.type, this.detail = ''});
  final int? id;
  final int tripId;
  final DateTime time;
  final TripEventType type;

  /// Non-personal technical detail (e.g. reason codes, confidence).
  final String detail;

  Map<String, Object?> toRow() => {
        'trip_id': tripId,
        'time_ms': time.millisecondsSinceEpoch,
        'type': type.name,
        'detail': detail,
      };

  factory TripEvent.fromRow(Map<String, Object?> r) => TripEvent(
        id: r['id'] as int,
        tripId: r['trip_id'] as int,
        time: DateTime.fromMillisecondsSinceEpoch(r['time_ms'] as int),
        type: TripEventType.values.firstWhere((e) => e.name == r['type'], orElse: () => TripEventType.early),
        detail: (r['detail'] as String?) ?? '',
      );
}

/// Periodic sample for the attention timeline. [attention] null = camera
/// not tracking at that moment (drawn as a gap, never interpolated).
class TripSample {
  const TripSample({required this.time, this.attention, this.speedKmh});
  final DateTime time;
  final double? attention;
  final double? speedKmh;
}

class RoutePoint {
  const RoutePoint(this.time, this.lat, this.lon);
  final DateTime time;
  final double lat;
  final double lon;
}

class EmergencyRecord {
  const EmergencyRecord({
    this.id,
    required this.time,
    required this.trigger,
    required this.outcome,
    required this.summary,
  });
  final int? id;
  final DateTime time;
  final String trigger;
  final String outcome;

  /// Human-readable per-contact status with masked phone numbers.
  final String summary;
}
