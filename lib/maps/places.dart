import 'dart:math' as math;
import 'dart:typed_data';

import 'package:vector_tile/vector_tile.dart';

import 'pmtiles.dart';

// Kuntosalit ja ulkokuntosalit ladatuista karttapaketeista (käyttäjä 26.12.). Paikat ovat paketeissa valmiina
// (Protomapsin pois-taso, OpenStreetMap), kartan tyyli ei vain piirrä niitä. Ei verkkoliikennettä.

/// Näytettävät paikat: leisure=fitness_centre ja leisure=fitness_station.
const placeKinds = {'fitness_centre', 'fitness_station'};

class MapPlace {
  final String kind, name;
  final double lat, lon;
  const MapPlace(this.kind, this.name, this.lat, this.lon);

  bool get outdoor => kind == 'fitness_station';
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
      if (kind == null || !placeKinds.contains(kind)) continue;
      for (final c in f.decodePoint()) {
        if (c[0] < 0 || c[1] < 0 || c[0] >= layer.extent || c[1] >= layer.extent) continue;
        final m = math.pi * (1 - 2 * (y + c[1] / layer.extent) / n);
        out.add(
          MapPlace(
            kind,
            props['name']?.dartStringValue ?? '',
            math.atan((math.exp(m) - math.exp(-m)) / 2) * 180 / math.pi,
            (x + c[0] / layer.extent) / n * 360 - 180,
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
          final dy = (a.lat - b.lat) * 111320, dx = (a.lon - b.lon) * 111320 * math.cos(a.lat * math.pi / 180);
          return dx * dx + dy * dy < 80 * 80;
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
