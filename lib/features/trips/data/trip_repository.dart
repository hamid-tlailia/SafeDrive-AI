import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../domain/trip_models.dart';

/// Local SQLite persistence for trips, events, timeline samples, routes and
/// emergency history. All queries are parameterised.
class TripRepository {
  TripRepository({DatabaseFactory? factory, String? path})
      : _factory = factory ?? databaseFactory,
        _dbPath = path;

  final DatabaseFactory _factory;
  final String? _dbPath;
  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final path = _dbPath ?? p.join(await getDatabasesPath(), 'safedrive.db');
    _db = await _factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
        onCreate: (d, v) async {
          await d.execute('''CREATE TABLE trips(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            start_ms INTEGER NOT NULL, end_ms INTEGER,
            distance_m REAL NOT NULL DEFAULT 0, avg_speed REAL, max_speed REAL,
            avg_attention REAL, min_attention REAL,
            early INTEGER NOT NULL DEFAULT 0, critical INTEGER NOT NULL DEFAULT 0,
            crash INTEGER NOT NULL DEFAULT 0, emergency INTEGER NOT NULL DEFAULT 0,
            manual INTEGER NOT NULL DEFAULT 0)''');
          await d.execute('''CREATE TABLE trip_events(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            trip_id INTEGER NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
            time_ms INTEGER NOT NULL, type TEXT NOT NULL, detail TEXT)''');
          await d.execute('''CREATE TABLE trip_samples(
            trip_id INTEGER NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
            time_ms INTEGER NOT NULL, attention REAL, speed REAL)''');
          await d.execute('''CREATE TABLE route_points(
            trip_id INTEGER NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
            time_ms INTEGER NOT NULL, lat REAL NOT NULL, lon REAL NOT NULL)''');
          await d.execute('''CREATE TABLE emergency_history(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            time_ms INTEGER NOT NULL, trigger TEXT NOT NULL,
            outcome TEXT NOT NULL, summary TEXT NOT NULL)''');
          await d.execute('CREATE INDEX idx_events_trip ON trip_events(trip_id)');
          await d.execute('CREATE INDEX idx_samples_trip ON trip_samples(trip_id)');
          await d.execute('CREATE INDEX idx_route_trip ON route_points(trip_id)');
          await d.execute('CREATE INDEX idx_trips_start ON trips(start_ms)');
        },
      ),
    );
    return _db!;
  }

  Future<int> insertTrip(Trip t) async => (await db).insert('trips', t.toRow()..remove('id'));

  Future<void> updateTrip(Trip t) async {
    if (t.id == null) throw ArgumentError('trip without id');
    await (await db).update('trips', t.toRow()..remove('id'), where: 'id = ?', whereArgs: [t.id]);
  }

  Future<Trip?> getTrip(int id) async {
    final r = await (await db).query('trips', where: 'id = ?', whereArgs: [id], limit: 1);
    return r.isEmpty ? null : Trip.fromRow(r.first);
  }

  /// Trips newest first, optionally limited to a [day] (local date).
  Future<List<Trip>> listTrips({DateTime? day, int limit = 200}) async {
    String? where;
    List<Object>? args;
    if (day != null) {
      final from = DateTime(day.year, day.month, day.day);
      final to = from.add(const Duration(days: 1));
      where = 'start_ms >= ? AND start_ms < ?';
      args = [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch];
    }
    final r = await (await db).query('trips', where: where, whereArgs: args, orderBy: 'start_ms DESC', limit: limit);
    return r.map(Trip.fromRow).toList();
  }

  Future<void> addEvent(TripEvent e) async => (await db).insert('trip_events', e.toRow());

  Future<List<TripEvent>> events(int tripId) async {
    final r = await (await db).query('trip_events', where: 'trip_id = ?', whereArgs: [tripId], orderBy: 'time_ms');
    return r.map(TripEvent.fromRow).toList();
  }

  Future<void> addSample(int tripId, TripSample s) async => (await db).insert('trip_samples', {
        'trip_id': tripId,
        'time_ms': s.time.millisecondsSinceEpoch,
        'attention': s.attention,
        'speed': s.speedKmh,
      });

  Future<List<TripSample>> samples(int tripId) async {
    final r = await (await db).query('trip_samples', where: 'trip_id = ?', whereArgs: [tripId], orderBy: 'time_ms');
    return r
        .map((m) => TripSample(
              time: DateTime.fromMillisecondsSinceEpoch(m['time_ms'] as int),
              attention: (m['attention'] as num?)?.toDouble(),
              speedKmh: (m['speed'] as num?)?.toDouble(),
            ))
        .toList();
  }

  Future<void> addRoutePoint(int tripId, RoutePoint pt) async => (await db).insert('route_points', {
        'trip_id': tripId,
        'time_ms': pt.time.millisecondsSinceEpoch,
        'lat': pt.lat,
        'lon': pt.lon,
      });

  Future<List<RoutePoint>> route(int tripId) async {
    final r = await (await db).query('route_points', where: 'trip_id = ?', whereArgs: [tripId], orderBy: 'time_ms');
    return r
        .map((m) => RoutePoint(
              DateTime.fromMillisecondsSinceEpoch(m['time_ms'] as int),
              (m['lat'] as num).toDouble(),
              (m['lon'] as num).toDouble(),
            ))
        .toList();
  }

  Future<void> deleteTrip(int id) async => (await db).delete('trips', where: 'id = ?', whereArgs: [id]);

  Future<void> deleteAllTrips() async {
    final d = await db;
    await d.transaction((tx) async {
      await tx.delete('route_points');
      await tx.delete('trip_samples');
      await tx.delete('trip_events');
      await tx.delete('trips');
    });
  }

  /// Retention policy: removes finished trips older than [days].
  Future<int> purgeOlderThan(int days, {DateTime? now}) async {
    final cutoff = (now ?? DateTime.now()).subtract(Duration(days: days)).millisecondsSinceEpoch;
    return (await db).delete('trips', where: 'start_ms < ? AND end_ms IS NOT NULL', whereArgs: [cutoff]);
  }

  /// Closes trips left open by a crash/kill of the app.
  Future<void> closeDanglingTrips() async {
    final d = await db;
    final open = await d.query('trips', where: 'end_ms IS NULL');
    for (final r in open) {
      final id = r['id'] as int;
      final last = await d.rawQuery('SELECT MAX(time_ms) AS t FROM trip_samples WHERE trip_id = ?', [id]);
      final end = (last.first['t'] as int?) ?? r['start_ms'] as int;
      await d.update('trips', {'end_ms': end}, where: 'id = ?', whereArgs: [id]);
    }
  }

  Future<void> addEmergency(EmergencyRecord e) async => (await db).insert('emergency_history', {
        'time_ms': e.time.millisecondsSinceEpoch,
        'trigger': e.trigger,
        'outcome': e.outcome,
        'summary': e.summary,
      });

  Future<List<EmergencyRecord>> emergencies({int limit = 100}) async {
    final r = await (await db).query('emergency_history', orderBy: 'time_ms DESC', limit: limit);
    return r
        .map((m) => EmergencyRecord(
              id: m['id'] as int,
              time: DateTime.fromMillisecondsSinceEpoch(m['time_ms'] as int),
              trigger: m['trigger'] as String,
              outcome: m['outcome'] as String,
              summary: m['summary'] as String,
            ))
        .toList();
  }

  Future<void> deleteEmergencyHistory() async => (await db).delete('emergency_history');

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
