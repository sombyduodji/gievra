import 'dart:math' as math;

import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:vector_tile/vector_tile.dart';

import 'lipas.dart';
import 'pmtiles.dart';

// Liikuntapaikat ladatuista karttapaketeista (käyttäjä 26.12.). Paikat ovat paketeissa valmiina
// (Protomapsin pois-taso, OpenStreetMap), kartan tyyli ei vain piirrä niitä. Ei verkkoliikennettä.

/// Reittikartalla näytettävät: leisure=fitness_centre ja leisure=fitness_station.
const gymKinds = {'fitness_centre', 'fitness_station'};

/// Liikuntapaikat-kartan ryhmät (suodattimet). Nimet tallentuvat asetuksiin (place_hidden): älä muuta.
enum PlaceGroup { gym, games, swim, hike, routes, winter }

const _groups = {
  'fitness_centre': PlaceGroup.gym,
  'fitness_station': PlaceGroup.gym,
  'sports_centre': PlaceGroup.gym,
  'sports_hall': PlaceGroup.gym,
  'track': PlaceGroup.gym,
  'stadium': PlaceGroup.gym,
  'pitch': PlaceGroup.games,
  'disc_golf_course': PlaceGroup.games,
  'golf_course': PlaceGroup.games,
  'miniature_golf': PlaceGroup.games,
  'bowling_alley': PlaceGroup.games,
  'beach': PlaceGroup.swim,
  'swimming_area': PlaceGroup.swim,
  'bathing_place': PlaceGroup.swim,
  'swimming_pool': PlaceGroup.swim,
  'water_park': PlaceGroup.swim,
  'shelter': PlaceGroup.hike,
  'firepit': PlaceGroup.hike,
  'bbq': PlaceGroup.hike,
  'picnic_site': PlaceGroup.hike,
  'viewpoint': PlaceGroup.hike,
  'camp_site': PlaceGroup.hike,
  'wilderness_hut': PlaceGroup.hike,
  'alpine_hut': PlaceGroup.hike,
  'bird_hide': PlaceGroup.hike,
  'trailhead': PlaceGroup.hike,
  'ice_rink': PlaceGroup.winter,
  'winter_sports': PlaceGroup.winter,
  'ski': PlaceGroup.winter,
  // Vain Lipaksessa (lib/maps/lipas.dart).
  'activity_park': PlaceGroup.gym,
  'winter_swim': PlaceGroup.swim,
  'hut': PlaceGroup.hike,
  'lodge': PlaceGroup.hike,
  'nature_area': PlaceGroup.hike,
  'sledding': PlaceGroup.winter,
  'ski_track': PlaceGroup.winter,
  'fitness_trail': PlaceGroup.routes,
  'hiking_trail': PlaceGroup.routes,
  'nature_trail': PlaceGroup.routes,
  'outdoor_route': PlaceGroup.routes,
  'cycling_route': PlaceGroup.routes,
  'mtb_route': PlaceGroup.routes,
  'canoe_route': PlaceGroup.routes,
};

/// Ampuma- ja moottoriradat ym. eivät ole liikuntapaikkoja tässä merkityksessä.
const _notSport = {'shooting', 'motor', 'karting', 'paintball', 'horse_racing', 'dog_agility', 'billiards'};
const _winterSport = {'ice_hockey', 'ice_skating', 'curling', 'skiing', 'ski_jumping'};
const _gymSport = {'fitness', 'athletics', 'running', 'parkour', 'climbing', 'gymnastics'};
const _halls = {'sports_centre', 'sports_hall', 'pitch', 'track', 'stadium'};

/// Ryhmä OpenStreetMapin lajin ja tarkenteen (ensimmäinen urheilulaji) mukaan; null = ei näytetä.
PlaceGroup? placeGroup(String kind, String sport) {
  final g = _groups[kind];
  if (g == null || !_halls.contains(kind)) return g;
  if (_notSport.contains(sport)) return null;
  if (_winterSport.contains(sport)) return PlaceGroup.winter;
  if (sport == 'swimming') return PlaceGroup.swim;
  return kind == 'pitch' && _gymSport.contains(sport) ? PlaceGroup.gym : g;
}

class MapPlace {
  final String kind, name;
  final double lat, lon;

  /// Ensimmäinen urheilulaji (OpenStreetMap sport), esim. "tennis"; tyhjä, jos ei tiedossa.
  final String sport;

  /// Kotisivu (Lipas); tyhjä, jos ei tiedossa.
  final String www;
  const MapPlace(this.kind, this.name, this.lat, this.lon, [this.sport = '', this.www = '']);

  bool get outdoor => kind == 'fitness_station';
  PlaceGroup get group => placeGroup(kind, sport) ?? PlaceGroup.gym;

  /// Etäisyys metreinä (tasoprojektio riittää kymmenien kilometrien matkoilla).
  double metersTo(double lat2, double lon2) {
    final dy = (lat - lat2) * 111320, dx = (lon - lon2) * 111320 * math.cos((lat + lat2) / 2 * math.pi / 180);
    return math.sqrt(dx * dx + dy * dy);
  }

  /// Kohta, johon kartta siirtyy ja reittiohjeet vievät, kun katsotaan pisteestä [lat], [lon].
  (double, double) spotFrom(double lat, double lon) => (this.lat, this.lon);
}

/// Reitti (hiihtolatu, retkeilyreitti …): etäisyys lähimpään kohtaan, sijaintina alkupiste.
class RoutePlace extends MapPlace {
  final String id;
  final List<List<(double, double)>> lines; // (lat, lon)
  final int length; // metreinä
  RoutePlace(this.id, String kind, String name, this.lines, this.length, String www)
    : super(kind, name, lines.first.first.$1, lines.first.first.$2, '', www);

  (double, double, double) _nearest(double lat, double lon) {
    final kx = 111320 * math.cos(lat * math.pi / 180), ky = 111320.0;
    var best = double.infinity, bx = 0.0, by = 0.0;
    for (final l in lines) {
      for (var i = 0; i < l.length; i++) {
        final a = l[i == 0 ? 0 : i - 1], b = l[i];
        final ax = (a.$2 - lon) * kx, ay = (a.$1 - lat) * ky;
        final dx = (b.$2 - a.$2) * kx, dy = (b.$1 - a.$1) * ky, l2 = dx * dx + dy * dy;
        final t = l2 == 0 ? 0.0 : (-(ax * dx + ay * dy) / l2).clamp(0.0, 1.0);
        final x = ax + t * dx, y = ay + t * dy, d = x * x + y * y;
        if (d < best) (best, bx, by) = (d, x, y);
      }
    }
    return (math.sqrt(best), lat + by / ky, lon + bx / kx);
  }

  @override
  double metersTo(double lat2, double lon2) => _nearest(lat2, lon2).$1;

  /// Reitin alku, jos se on lähellä; pitkällä reitillä sen lähin kohta.
  @override
  (double, double) spotFrom(double lat, double lon) {
    if (super.metersTo(lat, lon) < 10000) return (this.lat, this.lon);
    final (_, y, x) = _nearest(lat, lon);
    return (y, x);
  }
}

String _plain(String s) => s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
const _indoor = {'fitness_centre', 'sports_centre', 'sports_hall'};

/// Onko OpenStreetMapin paikka [osm] sama kuin Lipaksen [lipas]. Samassa talossa voi olla monta salia, joten ne
/// yhdistetään vain nimen perusteella.
bool samePlace(MapPlace osm, MapPlace lipas) {
  if (lipas is RoutePlace || osm.group != lipas.group) return false;
  final d = osm.metersTo(lipas.lat, lipas.lon);
  if (d > 250) return false;
  final a = _plain(osm.name), b = _plain(lipas.name);
  if (a.length > 3 && b.length > 3 && (a.contains(b) || b.contains(a))) return true;
  if (a.isNotEmpty && (_indoor.contains(osm.kind) || _indoor.contains(lipas.kind))) return false;
  final sport = osm.sport == lipas.sport || osm.sport.isEmpty || lipas.sport.isEmpty;
  return sport && d < (a.isEmpty ? 60 : 40);
}

/// Laatan pois-taso yksinään: teiden ja rakennusten purku jää pois (kaupungissa laatta on iso).
Uint8List poisLayerOf(Uint8List tile) {
  final out = BytesBuilder(copy: false);
  var p = 0;
  int varint() {
    var v = 0, shift = 0;
    while (true) {
      final c = tile[p++];
      v |= (c & 0x7f) << shift;
      if (c < 0x80) return v;
      shift += 7;
    }
  }

  while (p < tile.length) {
    final start = p;
    if (varint() != 0x1a) break; // vain tasot (kenttä 3)
    final end = varint() + p;
    // Tason nimi (kenttä 1) on Protomapsin laatoissa ensimmäisenä; muuten taso otetaan varmuuden vuoksi mukaan.
    final named = p < end && tile[p] == 0x0a;
    final name = named ? String.fromCharCodes(tile, p + 2, math.min(end, p + 2 + tile[p + 1])) : 'pois';
    if (name == 'pois') out.add(Uint8List.sublistView(tile, start, end));
    p = end;
  }
  return out.takeBytes();
}

/// Paikat yhdestä laatasta. Naapurilaatan reunuksen pisteet jätetään pois (ne tulevat omasta laatastaan).
List<MapPlace> placesInTile(Uint8List tile, int z, int x, int y) {
  final pois = poisLayerOf(tile);
  if (pois.isEmpty) return const [];
  final n = 1 << z, out = <MapPlace>[];
  for (final layer in VectorTile.fromBytes(bytes: pois).layers) {
    if (layer.name != 'pois') continue;
    for (final f in layer.features) {
      if (f.type != VectorTileGeomType.POINT) continue;
      final props = f.decodeProperties();
      final kind = props['kind']?.dartStringValue;
      if (kind == null) continue;
      final sport = (props['kind_detail']?.dartStringValue ?? '').split(';').first.trim();
      if (placeGroup(kind, sport) == null) continue;
      final name = props['name']?.dartStringValue ?? '';
      // Nimetön uima-allas on yleensä pihan oma allas.
      if (kind == 'swimming_pool' && name.isEmpty) continue;
      for (final c in f.decodePoint()) {
        if (c[0] < 0 || c[1] < 0 || c[0] >= layer.extent || c[1] >= layer.extent) continue;
        final m = math.pi * (1 - 2 * (y + c[1] / layer.extent) / n);
        out.add(
          MapPlace(
            kind,
            name,
            math.atan((math.exp(m) - math.exp(-m)) / 2) * 180 / math.pi,
            (x + c[0] / layer.extent) / n * 360 - 180,
            sport,
          ),
        );
      }
    }
  }
  return out;
}

/// Sama paikka voi olla OpenStreetMapissa pisteenä ja rakennuksena: saman niminen alle 80 m:n päässä kerran.
List<MapPlace> uniquePlaces(Iterable<MapPlace> all) {
  final out = <MapPlace>[];
  for (final a in all) {
    final dup =
        a.name.isNotEmpty &&
        out.any((b) {
          if (b.name != a.name || b.kind != a.kind) return false;
          return a.metersTo(b.lat, b.lon) < 80;
        });
    if (!dup) out.add(a);
  }
  return out;
}

/// Laattojen paikat muistissa (vain harvat ja pienet tiedot, enintään [_max] laattaa).
class PlaceCache {
  final List<PmTilesFile> files;
  PlaceCache(List<PmTilesFile> files)
    : files = [
        for (final f in files)
          if (f.maxZoom >= 14) f,
      ];
  static const _max = 600;
  final _tiles = <(int, int), List<MapPlace>>{};

  /// Tarkin taso, jolta paikat luetaan (null = ei tarkkoja karttoja).
  int? get zoom => files.isEmpty ? null : files.map((f) => f.maxZoom).reduce(math.max);

  List<MapPlace>? peek(int x, int y) => _tiles[(x, y)];

  Future<void> load(int x, int y) async {
    if (_tiles.containsKey((x, y))) return;
    final z = zoom!;
    var found = const <MapPlace>[];
    for (final f in files) {
      if (f.maxZoom != z) continue;
      try {
        final b = await f.tile(z, x, y);
        if (b == null) continue;
        found = placesInTile(b, z, x, y);
      } catch (_) {
        // Rikkinäinen laatta: ei paikkoja, kartta näkyy muuten.
      }
      break;
    }
    if (_tiles.length >= _max) _tiles.remove(_tiles.keys.first);
    _tiles[(x, y)] = found;
  }
}

/// Paikat pisteen ympäriltä lähimmästä laatasta ulospäin, löydetyt kertyvät. Uusi [focus] keskeyttää edellisen haun.
class PlaceFinder extends ChangeNotifier {
  final PlaceCache cache;

  /// Suomen paikat sovelluksen mukana; toimii ilman ladattuja karttojakin.
  final LipasData? lipas;
  PlaceFinder(this.cache, {this.lipas});

  /// Haetaan aina tälle säteelle, ja [maxKm] asti vain, jos paikkoja löytyi vähän.
  static const nearKm = 10.0, maxKm = 25.0;

  final _done = <(int, int)>{};
  final _cells = <String>{}, _routes = <String>{};
  final _grid = <(int, int), List<MapPlace>>{}; // Lipaksen paikat noin 500 m:n ruuduissa
  final _byName = <String, List<MapPlace>>{};
  final places = <MapPlace>[];
  bool busy = false;
  int _gen = 0;

  static (int, int) _square(MapPlace p) => ((p.lat * 200).floor(), (p.lon * 100).floor());

  bool _inLipas(MapPlace p) {
    final (y, x) = _square(p);
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (_grid[(y + dy, x + dx)]?.any((l) => samePlace(p, l)) ?? false) return true;
      }
    }
    return false;
  }

  void _addLipas(double lat, double lon) {
    for (final c in lipas?.cellsNear(lat, lon, maxKm) ?? const <String>[]) {
      if (!_cells.add(c)) continue;
      try {
        for (final p in lipas!.cell(c)) {
          if (p is RoutePlace) {
            if (_routes.add(p.id)) places.add(p);
          } else {
            (_grid[_square(p)] ??= []).add(p);
            _add(p);
          }
        }
      } catch (_) {
        // Viallinen ruutu: muut paikat näkyvät silti.
      }
    }
  }

  void _add(MapPlace p) {
    if (p.name.isNotEmpty) {
      final same = _byName.putIfAbsent('${p.kind} ${p.name}', () => []);
      if (same.any((b) => b.metersTo(p.lat, p.lon) < 80)) return;
      same.add(p);
    }
    places.add(p);
  }

  /// [enough]: löytyikö lähialueelta jo tarpeeksi (kysytään, kun [nearKm] on luettu).
  Future<void> focus(double lat, double lon, {bool Function()? enough}) async {
    final z = cache.zoom, gen = ++_gen;
    // Lipas ensin: OpenStreetMapin samoja paikkoja ei lisätä toiseen kertaan.
    _addLipas(lat, lon);
    if (z == null) {
      notifyListeners();
      return;
    }
    final n = 1 << z, r = lat.clamp(-85.0, 85.0) * math.pi / 180;
    final cx = ((lon + 180) / 360 * n).floor();
    final cy = ((1 - math.log(math.tan(r) + 1 / math.cos(r)) / math.pi) / 2 * n).floor();
    final tileKm = 40075 * math.cos(r) / n;
    busy = true;
    notifyListeners();
    final since = Stopwatch()..start();
    for (var ring = 0; ring * tileKm <= maxKm; ring++) {
      if (ring * tileKm > nearKm && (enough?.call() ?? true)) break;
      for (var dy = -ring; dy <= ring; dy++) {
        // Renkaan reuna: ylä- ja alarivi kokonaan, muista vain päät.
        for (var dx = -ring; dx <= ring; dx += dy.abs() == ring || ring == 0 ? 1 : 2 * ring) {
          final x = cx + dx, y = cy + dy;
          if (x < 0 || y < 0 || x >= n || y >= n || _done.contains((x, y))) continue;
          await cache.load(x, y);
          if (gen != _gen) return;
          _done.add((x, y));
          for (final p in cache.peek(x, y) ?? const <MapPlace>[]) {
            if (!_inLipas(p)) _add(p);
          }
          if (since.elapsedMilliseconds > 300) {
            since.reset();
            notifyListeners();
            // Näytölle vuoro myös silloin, kun laatat tulevat muistista.
            await Future<void>.delayed(Duration.zero);
            if (gen != _gen) return;
          }
        }
      }
    }
    busy = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _gen++;
    super.dispose();
  }
}
