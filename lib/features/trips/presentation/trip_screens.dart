import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/routing/app_scope.dart';
import '../../../core/routing/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/attention_chart.dart';
import '../../../shared/widgets/glow_widgets.dart';
import '../domain/trip_models.dart';

String formatDuration(AppLocalizations l, Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  return h > 0 ? l.tripHoursMinutes(h, m) : l.tripMinutes(d.inMinutes);
}

String attentionLabel(AppLocalizations l, double? v) {
  if (v == null) return l.tripNoData;
  if (v >= 90) return l.tripExcellent;
  if (v >= 75) return l.tripGood;
  if (v >= 50) return l.tripFair;
  return l.tripPoor;
}

Color attentionColor(double? v) {
  if (v == null) return AppColors.textMuted;
  if (v >= 75) return AppColors.green;
  if (v >= 50) return AppColors.orange;
  return AppColors.red;
}

/// Drowsiness index colour (1 - attention): green / orange / red.
Color drowsinessColor(double v) => v < 0.25 ? AppColors.green : (v < 0.5 ? AppColors.orange : AppColors.red);

class TripHistoryScreen extends StatefulWidget {
  const TripHistoryScreen({super.key, this.embedded = false});
  final bool embedded;
  @override
  State<TripHistoryScreen> createState() => _TripHistoryScreenState();
}

class _TripHistoryScreenState extends State<TripHistoryScreen> {
  DateTime? _day;
  late Future<List<Trip>> _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reload();
  }

  void _reload() => _future = context.scope.trips.listTrips(day: _day);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final locale = Localizations.localeOf(context).toString();
    final body = SafeArea(
      child: Column(children: [
        ScreenHeader(
          title: l.tripsTitle,
          showBack: !widget.embedded,
          trailing: IconButton(
            tooltip: l.tripFilterDate,
            icon: Icon(_day == null ? Icons.calendar_month_rounded : Icons.event_busy_rounded, color: AppColors.cyan),
            onPressed: () async {
              if (_day != null) {
                setState(() {
                  _day = null;
                  _reload();
                });
                return;
              }
              final now = DateTime.now();
              final d = await showDatePicker(
                context: context,
                firstDate: now.subtract(const Duration(days: 3650)),
                lastDate: now,
                initialDate: now,
              );
              if (d != null) {
                setState(() {
                  _day = d;
                  _reload();
                });
              }
            },
          ),
        ),
        if (_day != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(Fmt(locale).fullDate(_day!), style: const TextStyle(color: AppColors.cyan)),
          ),
        Expanded(
          child: FutureBuilder<List<Trip>>(
            future: _future,
            builder: (context, snap) {
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final list = snap.data!;
              if (list.isEmpty) {
                return Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.route_rounded, size: 56, color: AppColors.textFaint),
                    const SizedBox(height: 8),
                    Text(l.tripsEmpty, style: const TextStyle(color: AppColors.textMuted)),
                  ]),
                );
              }
              return RefreshIndicator(
                onRefresh: () async => setState(_reload),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final t = list[i];
                    final f = Fmt(locale);
                    return GlowCard(
                      onTap: () async {
                        await Navigator.of(context).pushNamed(Routes.tripDetails, arguments: t.id);
                        if (mounted) setState(_reload);
                      },
                      child: Row(children: [
                        NeonRing(
                          size: 56,
                          stroke: 4,
                          color: attentionColor(t.avgAttention),
                          progress: (t.avgAttention ?? 0) / 100,
                          child: Text(t.avgAttention == null ? '—' : '${t.avgAttention!.round()}',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${f.shortDate(t.start)} • ${f.time(t.start)}',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                            const SizedBox(height: 2),
                            Text(
                              t.inProgress
                                  ? l.tripInProgress
                                  : '${l.tripKm((t.distanceM / 1000).toStringAsFixed(1))} • ${formatDuration(l, t.duration)}',
                              style: const TextStyle(color: AppColors.textMuted),
                            ),
                          ]),
                        ),
                        if (t.criticalWarnings > 0) const Icon(Icons.warning_rounded, color: AppColors.red, size: 20),
                        if (t.earlyWarnings > 0) const Icon(Icons.warning_amber_rounded, color: AppColors.orange, size: 20),
                        const Icon(Icons.chevron_right_rounded, color: AppColors.textFaint),
                      ]),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ]),
    );
    return widget.embedded ? body : Scaffold(body: body);
  }
}

class _TripData {
  _TripData(this.trip, this.samples, this.events, this.route);
  final Trip trip;
  final List<TripSample> samples;
  final List<TripEvent> events;
  final List<RoutePoint> route;
}

class TripDetailsScreen extends StatefulWidget {
  const TripDetailsScreen({super.key, required this.tripId});
  final int tripId;
  @override
  State<TripDetailsScreen> createState() => _TripDetailsScreenState();
}

class _TripDetailsScreenState extends State<TripDetailsScreen> {
  Future<_TripData?>? _f;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _f ??= _load();
  }

  Future<_TripData?> _load() async {
    final r = context.scope.trips;
    final t = await r.getTrip(widget.tripId);
    if (t == null) return null;
    return _TripData(t, await r.samples(t.id!), await r.events(t.id!), await r.route(t.id!));
  }

  Future<void> _delete() async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(l.tripDeleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(l.delete, style: const TextStyle(color: AppColors.red))),
        ],
      ),
    );
    if (ok == true && mounted) {
      await context.scope.trips.deleteTrip(widget.tripId);
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final locale = Localizations.localeOf(context).toString();
    return Scaffold(
      body: GlowBackground(
        intensity: 0.12,
        child: SafeArea(
          child: FutureBuilder<_TripData?>(
            future: _f,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final d = snap.data;
              if (d == null) return Center(child: Text(l.tripNoData));
              final t = d.trip;
              final f = Fmt(locale);
              final points = d.samples
                  .map((s) => ChartPoint(s.time, s.attention == null ? double.nan : 1 - s.attention! / 100))
                  .toList();
              // Mark warnings on the timeline at the nearest sample.
              for (final e in d.events.where((e) => e.type == TripEventType.early || e.type == TripEventType.critical)) {
                points.add(ChartPoint(
                  e.time,
                  e.type == TripEventType.critical ? 0.85 : 0.5,
                  marker: e.type == TripEventType.critical ? AppColors.red : AppColors.orange,
                ));
              }
              points.sort((a, b) => a.time.compareTo(b.time));

              return ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                ScreenHeader(
                  title: l.tripTitle,
                  trailing: IconButton(
                    tooltip: l.tripDelete,
                    icon: const Icon(Icons.delete_outline_rounded, color: AppColors.textMuted),
                    onPressed: _delete,
                  ),
                ),
                GlowCard(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(children: [
                    Text(f.fullDate(t.start), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    Text(
                      '${f.time(t.start)} – ${t.end == null ? l.tripInProgress : f.time(t.end!)}',
                      style: const TextStyle(fontSize: 16, color: AppColors.textMuted),
                    ),
                  ]),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: _Metric(
                      icon: Icons.add_road_rounded,
                      label: l.tripDistance,
                      value: l.tripKm((t.distanceM / 1000).toStringAsFixed(t.distanceM < 10000 ? 1 : 0)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Metric(icon: Icons.schedule_rounded, label: l.tripDuration, value: formatDuration(l, t.duration)),
                  ),
                ]),
                const SizedBox(height: 10),
                GlowCard(
                  child: Row(children: [
                    NeonRing(
                      size: 104,
                      stroke: 8,
                      color: attentionColor(t.avgAttention),
                      progress: (t.avgAttention ?? 0) / 100,
                      child: Text(
                        t.avgAttention == null ? '—' : '${t.avgAttention!.round()}%',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(l.tripAttention, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 10),
                        StatusChip(
                          label: attentionLabel(l, t.avgAttention),
                          color: attentionColor(t.avgAttention),
                          icon: t.avgAttention == null ? Icons.help_outline_rounded : Icons.check_circle_rounded,
                        ),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 10),
                GlowCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.tripDrowsinessIndex, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Row(children: [
                      _Legend(color: AppColors.green, label: l.legendNormal),
                      _Legend(color: AppColors.orange, label: l.legendWarning),
                      _Legend(color: AppColors.red, label: l.legendDanger),
                    ]),
                    const SizedBox(height: 8),
                    AttentionChart(
                      points: points,
                      color: AppColors.green,
                      height: 110,
                      showTimeAxis: true,
                      colorForValue: drowsinessColor,
                      emptyLabel: l.tripNoData,
                    ),
                  ]),
                ),
                const SizedBox(height: 10),
                GlowCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.tripSafetySummary, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    _Row(l.tripAvgSpeed, t.avgSpeedKmh == null ? l.notAvailable : l.tripKmh(t.avgSpeedKmh!.round().toString())),
                    _Row(l.tripMaxSpeed, t.maxSpeedKmh == null ? l.notAvailable : l.tripKmh(t.maxSpeedKmh!.round().toString())),
                    _Row(l.tripEarlyWarnings, '${t.earlyWarnings}', color: t.earlyWarnings > 0 ? AppColors.orange : null),
                    _Row(l.tripCriticalWarnings, '${t.criticalWarnings}', color: t.criticalWarnings > 0 ? AppColors.red : null),
                    _Row(l.tripCrashCandidates, '${t.crashCandidates}', color: t.crashCandidates > 0 ? AppColors.red : null),
                    _Row(l.tripEmergencies, '${t.emergencies}', color: t.emergencies > 0 ? AppColors.red : null),
                  ]),
                ),
                const SizedBox(height: 10),
                GlowCard(
                  padding: EdgeInsets.zero,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                      child: Text(l.tripRoute, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                    _RouteMap(route: d.route, events: d.events, tiles: context.scope.app.settings.loadMapTiles),
                  ]),
                ),
                const SizedBox(height: 24),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => GlowCard(
        child: Column(children: [
          Icon(icon, color: Colors.white, size: 30),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 15, color: AppColors.textMuted)),
          FittedBox(child: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
        ]),
      );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 14),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        ]),
      );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.color});
  final String label;
  final String value;
  final Color? color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(color: AppColors.textMuted))),
          Text(value, style: TextStyle(fontWeight: FontWeight.w700, color: color ?? AppColors.text)),
        ]),
      );
}

class _RouteMap extends StatelessWidget {
  const _RouteMap({required this.route, required this.events, required this.tiles});
  final List<RoutePoint> route;
  final List<TripEvent> events;
  final bool tiles;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (route.length < 2) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
        child: Text(l.tripNoRoute, style: const TextStyle(color: AppColors.textMuted)),
      );
    }
    final pts = route.map((r) => LatLng(r.lat, r.lon)).toList();
    LatLng nearest(DateTime t) => pts[route.indexWhere((r) => !r.time.isBefore(t)).clamp(0, pts.length - 1)];
    final markers = events
        .where((e) => e.type == TripEventType.early || e.type == TripEventType.critical || e.type == TripEventType.crashCandidate)
        .map((e) => Marker(
              point: nearest(e.time),
              width: 22,
              height: 22,
              child: Icon(Icons.warning_rounded,
                  size: 22, color: e.type == TripEventType.early ? AppColors.orange : AppColors.red),
            ))
        .toList();
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
      child: SizedBox(
        height: 200,
        child: FlutterMap(
          options: MapOptions(
            initialCameraFit: CameraFit.bounds(bounds: LatLngBounds.fromPoints(pts), padding: const EdgeInsets.all(24)),
            backgroundColor: AppColors.bgDeep,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag),
          ),
          children: [
            if (tiles)
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'qa.safedrive.safedrive_ai',
              ),
            PolylineLayer(polylines: [
              Polyline(points: pts, strokeWidth: 4, color: AppColors.cyan),
            ]),
            MarkerLayer(markers: [
              Marker(point: pts.first, width: 16, height: 16, child: const _Dot(color: AppColors.green)),
              Marker(point: pts.last, width: 16, height: 16, child: const _Dot(color: AppColors.blue)),
              ...markers,
            ]),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
      );
}
