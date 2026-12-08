import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/trips/data/trip_repository.dart';
import 'package:safedrive_ai/features/trips/domain/trip_models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late TripRepository repo;
  var n = 0;

  setUpAll(sqfliteFfiInit);
  setUp(() async {
    repo = TripRepository(factory: databaseFactoryFfiNoIsolate, path: 'file:trip_test_${n++}?mode=memory&cache=shared');
    await repo.deleteAllTrips();
    await repo.deleteEmergencyHistory();
  });
  tearDown(() => repo.close());

  test('insert, update and read a trip with events, samples, route', () async {
    final start = DateTime(2026, 3, 1, 8);
    final id = await repo.insertTrip(Trip(start: start));
    await repo.addEvent(TripEvent(tripId: id, time: start.add(const Duration(minutes: 5)), type: TripEventType.early, detail: 'perclos'));
    await repo.addSample(id, TripSample(time: start, attention: 95));
    await repo.addSample(id, TripSample(time: start.add(const Duration(seconds: 15))));
    await repo.addRoutePoint(id, RoutePoint(start, 25.28, 51.53));
    await repo.updateTrip(Trip(id: id, start: start, end: start.add(const Duration(hours: 1)), distanceM: 42000, earlyWarnings: 1));

    final t = (await repo.getTrip(id))!;
    expect(t.distanceM, 42000);
    expect(t.duration, const Duration(hours: 1));
    expect((await repo.events(id)).single.type, TripEventType.early);
    final s = await repo.samples(id);
    expect(s.first.attention, 95);
    expect(s.last.attention, isNull, reason: 'gaps are stored as null, never invented');
    expect((await repo.route(id)).single.lat, 25.28);
  });

  test('deleting a trip cascades to its events, samples and route', () async {
    final id = await repo.insertTrip(Trip(start: DateTime(2026)));
    await repo.addEvent(TripEvent(tripId: id, time: DateTime(2026), type: TripEventType.critical));
    await repo.addSample(id, TripSample(time: DateTime(2026), attention: 50));
    await repo.addRoutePoint(id, RoutePoint(DateTime(2026), 1, 2));
    await repo.deleteTrip(id);
    expect(await repo.getTrip(id), isNull);
    expect(await repo.events(id), isEmpty);
    expect(await repo.samples(id), isEmpty);
    expect(await repo.route(id), isEmpty);
  });

  test('date filter and retention purge', () async {
    final now = DateTime(2026, 6, 1, 12);
    await repo.insertTrip(Trip(start: now, end: now.add(const Duration(minutes: 10))));
    await repo.insertTrip(Trip(start: now.subtract(const Duration(days: 200)), end: now.subtract(const Duration(days: 200))));
    expect((await repo.listTrips(day: now)).length, 1);
    expect((await repo.listTrips()).length, 2);
    expect(await repo.purgeOlderThan(90, now: now), 1);
    expect((await repo.listTrips()).length, 1);
  });

  test('dangling trips (app killed mid-trip) are closed on startup', () async {
    final start = DateTime(2026, 1, 1, 9);
    final id = await repo.insertTrip(Trip(start: start));
    await repo.addSample(id, TripSample(time: start.add(const Duration(minutes: 30)), attention: 90));
    await repo.closeDanglingTrips();
    expect((await repo.getTrip(id))!.end, start.add(const Duration(minutes: 30)));
  });

  test('values with SQL metacharacters are stored literally (parameterised)', () async {
    final id = await repo.insertTrip(Trip(start: DateTime(2026)));
    await repo.addEvent(TripEvent(tripId: id, time: DateTime(2026), type: TripEventType.early, detail: "x'); DROP TABLE trips;--"));
    expect((await repo.events(id)).single.detail, "x'); DROP TABLE trips;--");
    expect(await repo.getTrip(id), isNotNull);
  });
}
