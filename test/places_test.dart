import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/maps/places.dart';

// Kuntosalit kartalla (26.12.). Laatat koottu käsin (MVT = protobuf), paikat keksittyjä.

List<int> varint(int v) => [for (; v >= 0x80; v >>= 7) v & 0x7f | 0x80, v];
List<int> len(int field, List<int> b) => [field << 3 | 2, ...varint(b.length), ...b];
int zig(int v) => (v << 1) ^ (v >> 63);

List<int> layer(String name, List<(String, String, int, int)> points) => len(3, [
  ...len(1, utf8.encode(name)),
  for (final (i, p) in points.indexed)
    ...len(2, [
      ...len(2, [
        0,
        i * 2,
        if (p.$2.isNotEmpty) ...[1, i * 2 + 1],
      ]),
      ...[3 << 3, 1],
      ...len(4, [9, ...varint(zig(p.$3)), ...varint(zig(p.$4))]),
    ]),
  ...len(3, utf8.encode('kind')),
  ...len(3, utf8.encode('name')),
  for (final p in points) ...[...len(4, len(1, utf8.encode(p.$1))), ...len(4, len(1, utf8.encode(p.$2)))],
  ...[5 << 3, ...varint(4096)],
  ...[15 << 3, 2],
]);

void main() {
  test('vain kuntosalit pois-tasolta, reunuksen pisteet pois, sijainti oikein', () {
    final tile = Uint8List.fromList([
      ...layer('roads', [('path', 'fitness_centre', 5, 5)]),
      ...layer('pois', [
        ('fitness_centre', 'Testisali Ä', 2048, 2048),
        ('fitness_station', '', 100, 100),
        ('playground', 'Leikkipuisto', 200, 200),
        ('fitness_centre', 'Naapurilaatan sali', -40, 100),
      ]),
    ]);
    final got = placesInTile(tile, 1, 1, 0); // laatan keskikohta: lon 90, lat 66,51
    expect(got.map((p) => (p.kind, p.name)), [('fitness_centre', 'Testisali Ä'), ('fitness_station', '')]);
    expect(got.first.lon, closeTo(90, 1e-9));
    expect(got.first.lat, closeTo(66.513, 1e-3));
    expect(got.last.outdoor, isTrue);
    expect(placesInTile(Uint8List.fromList(layer('roads', const [])), 1, 1, 0), isEmpty);
    expect(placesInTile(Uint8List(0), 1, 1, 0), isEmpty);
  });

  test('sama sali pisteenä ja rakennuksena näkyy kerran, nimettömät ja kaukaiset erikseen', () {
    const a = MapPlace('fitness_centre', 'Sali', 61, 25), near = MapPlace('fitness_centre', 'Sali', 61.0003, 25);
    const far = MapPlace('fitness_centre', 'Sali', 61.01, 25), x = MapPlace('fitness_station', '', 61, 25);
    expect(uniquePlaces([a, near, far, x, x]), [a, far, x, x]);
  });

  test('asetus tallentuu asetukset.md:hen, oletus päällä', () {
    final s = Settings();
    expect(s.mapGyms, isTrue);
    s.mapGyms = false;
    expect((Settings()..applyMarkdown(s.settingsToMarkdown())).mapGyms, isFalse);
  });
}
