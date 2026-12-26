import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../l10n.dart';
import '../models.dart' show fmtDec;
import '../theme.dart';
import 'places.dart';

/// Kuntosalit ja ulkokuntosalit merkkeinä kartalla, kun on lähennetty kaupunginosan tasolle. Napautus näyttää nimen.
class PlacesLayer extends StatefulWidget {
  final PlaceCache cache;
  const PlacesLayer({super.key, required this.cache});

  /// Kauempaa merkit peittäisivät kartan, ja laattoja olisi luettavana kymmeniä.
  static const minZoom = 13.5;

  @override
  State<PlacesLayer> createState() => _PlacesLayerState();
}

class _PlacesLayerState extends State<PlacesLayer> {
  Set<(int, int)> _want = const {};
  bool _busy = false;

  /// Näkyvän alueen laatat, keskeltä ulospäin.
  Set<(int, int)> _visible(MapCamera cam, int z) {
    final n = 1 << z, b = cam.visibleBounds;
    double tx(double lon) => (lon + 180) / 360 * n;
    double ty(double lat) {
      final r = lat.clamp(-85.0, 85.0) * math.pi / 180;
      return (1 - math.log(math.tan(r) + 1 / math.cos(r)) / math.pi) / 2 * n;
    }

    final cx = tx(cam.center.longitude) - .5, cy = ty(cam.center.latitude) - .5;
    final out = [
      for (var x = tx(b.west).floor(); x <= tx(b.east).floor(); x++)
        for (var y = ty(b.north).floor(); y <= ty(b.south).floor(); y++)
          if (x >= 0 && y >= 0 && x < n && y < n) (x, y),
    ];
    double d((int, int) t) => (t.$1 - cx) * (t.$1 - cx) + (t.$2 - cy) * (t.$2 - cy);
    out.sort((a, b) => d(a).compareTo(d(b)));
    return out.take(150).toSet();
  }

  /// Laatta kerrallaan: kartan siirto kesken luvun vaihtaa tavoitteen, vanhoja ei lueta loppuun.
  Future<void> _fill() async {
    if (_busy) return;
    _busy = true;
    try {
      while (mounted) {
        final next = _want.where((t) => widget.cache.peek(t.$1, t.$2) == null).firstOrNull;
        if (next == null) break;
        await widget.cache.load(next.$1, next.$2);
        if (mounted && (widget.cache.peek(next.$1, next.$2)?.isNotEmpty ?? false)) setState(() {});
      }
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cam = MapCamera.of(context);
    final z = widget.cache.zoom;
    if (z == null || cam.zoom < PlacesLayer.minZoom) {
      _want = const {};
      return const SizedBox.shrink();
    }
    _want = _visible(cam, z);
    if (_want.any((t) => widget.cache.peek(t.$1, t.$2) == null)) _fill();
    final cs = Theme.of(context).colorScheme;
    final places = uniquePlaces([
      for (final t in _want)
        for (final p in widget.cache.peek(t.$1, t.$2) ?? const <MapPlace>[])
          if (gymKinds.contains(p.kind)) p,
    ]);
    return MarkerLayer(
      markers: [
        for (final p in places)
          Marker(
            point: LatLng(p.lat, p.lon),
            width: 36,
            height: 36,
            child: Tooltip(
              message: placeLabel(p),
              triggerMode: TooltipTriggerMode.tap,
              showDuration: const Duration(seconds: 4),
              child: Center(
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: cs.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: cs.onSurfaceVariant, width: 1.5),
                  ),
                  child: Icon(p.outdoor ? Icons.park : Icons.fitness_center, size: 14, color: cs.onSurface),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// "Kuntosali · Nimi", nimettömälle pelkkä laji.
String placeLabel(MapPlace p) {
  final kind = placeKindLabel(p);
  return p.name.isEmpty ? kind : '$kind · ${p.name}';
}

/// Paikan laji käyttöliittymän kielellä, esim. "Tenniskenttä".
String placeKindLabel(MapPlace p) => switch ((p.kind, p.sport)) {
  ('fitness_station', _) => t('Ulkokuntosali'),
  ('fitness_centre', _) => t('Kuntosali'),
  ('disc_golf_course', _) => t('Frisbeegolfrata'),
  ('golf_course', _) => t('Golfkenttä'),
  ('miniature_golf', _) => t('Minigolf'),
  ('bowling_alley', _) => t('Keilahalli'),
  ('beach', _) => t('Uimaranta'),
  ('swimming_area' || 'bathing_place', _) => t('Uimapaikka'),
  ('swimming_pool', _) => t('Uima-allas'),
  ('water_park', _) => t('Vesipuisto'),
  // OpenStreetMapin shelter: laavu, kota tai pelkkä katos; tarkenne ei ole kartoissa mukana.
  ('shelter', _) => t('Laavu tai katos'),
  ('firepit', _) => t('Nuotiopaikka'),
  ('bbq', _) => t('Grillipaikka'),
  ('picnic_site', _) => t('Taukopaikka'),
  ('viewpoint', _) => t('Näköalapaikka'),
  ('camp_site', _) => t('Leiripaikka'),
  ('wilderness_hut', _) => t('Autiotupa'),
  ('alpine_hut', _) => t('Retkeilymaja'),
  ('bird_hide', _) => t('Lintutorni'),
  ('trailhead', _) => t('Reitin lähtöpaikka'),
  ('winter_sports', _) => t('Talviurheilupaikka'),
  ('ski', _) || (_, 'skiing') => t('Hiihtokeskus'),
  ('ice_rink', _) || (_, 'ice_hockey' || 'ice_skating') => t('Luistelupaikka'),
  (_, 'curling' || 'ski_jumping') => t('Talviurheilupaikka'),
  (_, 'swimming') => t('Uimahalli tai uimala'),
  (_, 'climbing' || 'climbing_adventure') => t('Kiipeilypaikka'),
  ('sports_centre', _) => t('Urheilukeskus'),
  ('sports_hall', _) => t('Liikuntahalli'),
  ('stadium', _) => t('Stadion'),
  ('track', _) => t('Urheilurata'),
  (_, 'tennis') => t('Tenniskenttä'),
  (_, 'padel') => t('Padelkenttä'),
  (_, 'soccer' || 'futsal') => t('Jalkapallokenttä'),
  (_, 'basketball') => t('Koripallokenttä'),
  (_, 'beachvolleyball') => t('Rantalentopallokenttä'),
  (_, 'volleyball') => t('Lentopallokenttä'),
  (_, 'table_tennis') => t('Pöytätennispaikka'),
  (_, 'skateboard' || 'bmx') => t('Skeittipaikka'),
  (_, 'pesäpallo') => t('Pesäpallokenttä'),
  (_, 'athletics' || 'running') => t('Yleisurheilukenttä'),
  (_, 'parkour') => t('Parkour-paikka'),
  (_, 'equestrian') => t('Ratsastuskenttä'),
  (_, 'cycling') => t('Pyöräilyalue'),
  ('activity_park', _) => t('Lähiliikuntapaikka'),
  ('winter_swim', _) => t('Talviuintipaikka'),
  ('hut', _) => t('Tupa'),
  ('lodge', _) => t('Ulkoilumaja'),
  ('nature_area', _) => t('Ulkoilualue'),
  ('sledding', _) => t('Pulkkamäki'),
  ('ski_track', _) => t('Hiihtolatu'),
  ('fitness_trail', _) => t('Kuntorata'),
  ('hiking_trail', _) => t('Retkeilyreitti'),
  ('nature_trail', _) => t('Luontopolku'),
  ('outdoor_route', _) => t('Ulkoilureitti'),
  ('cycling_route', _) => t('Pyöräilyreitti'),
  ('mtb_route', _) => t('Maastopyöräreitti'),
  ('canoe_route', _) => t('Melontareitti'),
  _ => t('Urheilukenttä'),
};

String placeGroupLabel(PlaceGroup g) => switch (g) {
  PlaceGroup.gym => t('Kuntoilu'),
  PlaceGroup.games => t('Pelit'),
  PlaceGroup.swim => t('Uinti'),
  PlaceGroup.hike => t('Retkeily'),
  PlaceGroup.routes => t('Reitit'),
  PlaceGroup.winter => t('Talvi'),
};

IconData placeGroupIcon(PlaceGroup g) => switch (g) {
  PlaceGroup.gym => Icons.fitness_center,
  PlaceGroup.games => Icons.sports_tennis,
  PlaceGroup.swim => Icons.pool,
  PlaceGroup.hike => Icons.hiking,
  PlaceGroup.routes => Icons.route,
  PlaceGroup.winter => Icons.ac_unit,
};

IconData placeIcon(MapPlace p) => switch ((p.kind, p.sport)) {
  ('fitness_station', _) => Icons.park,
  ('beach', _) => Icons.beach_access,
  ('shelter' || 'wilderness_hut' || 'alpine_hut' || 'hut' || 'lodge', _) => Icons.cabin,
  ('firepit', _) => Icons.local_fire_department,
  ('bbq', _) => Icons.outdoor_grill,
  ('viewpoint' || 'bird_hide', _) => Icons.visibility,
  ('nature_area', _) => Icons.forest,
  ('activity_park', _) => Icons.park,
  ('sledding', _) => Icons.sledding,
  ('ski_track', _) => Icons.downhill_skiing,
  ('fitness_trail', _) => Icons.directions_run,
  ('cycling_route' || 'mtb_route', _) || (_, 'cycling') => Icons.directions_bike,
  ('canoe_route', _) => Icons.kayaking,
  ('camp_site', _) => Icons.holiday_village,
  ('golf_course' || 'miniature_golf', _) => Icons.golf_course,
  ('disc_golf_course', _) => Icons.album,
  ('stadium', _) => Icons.stadium,
  ('pitch', 'soccer' || 'futsal') => Icons.sports_soccer,
  ('pitch', 'basketball') => Icons.sports_basketball,
  ('pitch', 'volleyball' || 'beachvolleyball') => Icons.sports_volleyball,
  ('pitch', 'skateboard' || 'bmx') => Icons.skateboarding,
  ('pitch', 'tennis' || 'padel' || 'table_tennis') => Icons.sports_tennis,
  ('pitch', _) when p.group == PlaceGroup.games => Icons.sports,
  _ => placeGroupIcon(p.group),
};

/// Ryhmän väri kuvakkeessa (luettava vaalealla ja tummalla pohjalla).
Color placeColor(BuildContext context, PlaceGroup g) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return switch (g) {
    PlaceGroup.gym => dark ? Sami.redLight : Sami.redDark,
    PlaceGroup.games => dark ? Sami.yellow : Sami.yellowDark,
    PlaceGroup.swim => dark ? Sami.blueLight : Sami.blue,
    PlaceGroup.hike || PlaceGroup.routes => dark ? Sami.greenLight : Sami.green,
    PlaceGroup.winter => Theme.of(context).colorScheme.onSurface,
  };
}

/// "Hiihtolatu", reitillä myös pituus: "Hiihtolatu, 5,2 km".
String placeKindText(MapPlace p) =>
    p is RoutePlace && p.length > 0 ? '${placeKindLabel(p)}, ${placeDistance(p.length.toDouble())}' : placeKindLabel(p);

/// "650 m" tai "1,2 km".
String placeDistance(double m) =>
    m < 995 ? t('{0} m', [(m / 10).round() * 10]) : t('{0} km', [fmtDec(m / 1000, m < 9950 ? 1 : 0)]);
