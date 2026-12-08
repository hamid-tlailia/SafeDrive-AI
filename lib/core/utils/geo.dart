import 'dart:math' as math;

/// Great-circle distance in metres (haversine).
double haversineMeters(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0;
  final dLat = _rad(lat2 - lat1);
  final dLon = _rad(lon2 - lon1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(lat1)) * math.cos(_rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.sqrt(a.toDouble()));
}

double _rad(double d) => d * math.pi / 180.0;

/// Google Maps compatible link for a coordinate. Coordinates are rounded to
/// 6 decimals (~0.1 m), which is more than GPS accuracy.
String mapsLink(double lat, double lon) =>
    'https://maps.google.com/?q=${lat.toStringAsFixed(6)},${lon.toStringAsFixed(6)}';

double mpsToKmh(double mps) => mps * 3.6;
