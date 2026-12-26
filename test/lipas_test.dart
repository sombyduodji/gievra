import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:treenipaivakirja/maps/lipas.dart';
import 'package:treenipaivakirja/maps/places.dart';

// Suomen liikuntapaikat sovelluksen mukana (tools/lipas_data.py): muoto, reitit, päällekkäisyydet ja oikea tiedosto.

/// Tiedosto samassa muodossa kuin työkalulla; ruudun avain "rivi,sarake".
LipasData lipasOf(Map<String, List<String>> cells) {
  final blob = BytesBuilder(), index = <String, List<int>>{};
  for (final MapEntry(:key, :value) in cells.entries) {
    final z = ZLibEncoder(raw: true).convert(utf8.encode(value.join('\n')));
    index[key] = [blob.length, z.length];
    blob.add(z);
  }
  final head = utf8.encode(jsonEncode({'date': '2026-12-26', 'cells': index}));
  return LipasData.parse(
    Uint8List.fromList([
      ...ascii.encode('GLP1'),
      ...(ByteData(4)..setUint32(0, head.length, Endian.little)).buffer.asUint8List(),
      ...head,
      ...blob.takeBytes(),
    ]),
  );
}

/// Google-polyline tarkkuudella 1/20000 astetta.
String encode(List<(double, double)> pts) {
  final out = StringBuffer();
  var py = 0, px = 0;
  for (final (lat, lon) in pts) {
    final y = (lat * 2e4).round(), x = (lon * 2e4).round();
    for (final d in [y - py, x - px]) {
      var v = d < 0 ? ~(d << 1) : d << 1;
      while (v >= 0x20) {
        out.writeCharCode((0x20 | (v & 0x1f)) + 63);
        v >>= 5;
      }
      out.writeCharCode(v + 63);
    }
    (py, px) = (y, x);
  }
  return out.toString();
}

void main() {
  final track = [(60.10, 25.10), (60.12, 25.10), (60.12, 25.60)];
  final data = lipasOf({
    '240,50': [
      'P\tpitch\ttennis\t6010000\t2510000\tTestikenttä\thttps://example.invalid/',
      'L\t7\tski_track\t5200\tTestilatu\t\t${encode(track)}',
    ],
    '240,51': ['R\t240,50\t7'],
  });

  test('paikka ja reitti; reitti löytyy myös ruudusta, jonka läpi se vain kulkee', () {
    final [p, r] = data.cell('240,50');
    expect((p.name, p.sport, p.lat, p.lon, p.www), ('Testikenttä', 'tennis', 60.1, 25.1, 'https://example.invalid/'));
    r as RoutePlace;
    expect((r.kind, r.group, r.length, r.lines.single.length), ('ski_track', PlaceGroup.winter, 5200, 3));
    expect(r.metersTo(60.11, 25.10), lessThan(10));
    expect(r.metersTo(60.13, 25.40), closeTo(1113, 30), reason: 'janan keskeltä, ei kärjestä');
    expect(r.spotFrom(60.11, 25.10), (r.lat, r.lon), reason: 'alku lähellä');
    final far = r.spotFrom(60.12, 25.55);
    expect(far.$2, closeTo(25.55, .001), reason: 'pitkällä reitillä lähin kohta');
    expect((data.cell('240,51').single as RoutePlace).id, '7');
    expect(data.cellsNear(60.1, 25.45, 10), ['240,50', '240,51']);
  });

  test('haku ilman karttoja: jokainen kerran, vaikka reitti on kahdessa ruudussa', () async {
    final f = PlaceFinder(PlaceCache(const []), lipas: data);
    await f.focus(60.1, 25.45);
    await f.focus(60.11, 25.46);
    expect(f.places.map((p) => p.name), ['Testikenttä', 'Testilatu']);
    f.dispose();
  });

  test('sama paikka OpenStreetMapissa ja Lipaksessa', () {
    MapPlace at(String kind, String name, double north, [String sport = '']) =>
        MapPlace(kind, name, 60 + north / 111320, 25, sport);
    final court = at('pitch', 'Kylän tenniskenttä', 0, 'tennis');
    expect(samePlace(at('pitch', '', 30, 'tennis'), court), isTrue);
    expect(samePlace(at('pitch', '', 30, 'soccer'), court), isFalse);
    expect(samePlace(at('pitch', '', 100, 'tennis'), court), isFalse);
    expect(samePlace(at('shelter', '', 10), court), isFalse);
    final gym = at('fitness_centre', 'Testisali Lahti', 0);
    expect(samePlace(at('fitness_centre', 'TestiSali', 120), gym), isTrue);
    expect(samePlace(at('fitness_centre', 'Toinen Sali', 20), gym), isFalse, reason: 'kaksi salia samassa talossa');
  });

  test('sovelluksen tiedosto: lajit tunnetaan, sijainnit Suomessa, vain verkko-osoitteita', () async {
    final real = LipasData.parse(File('assets/lipas/lipas.bin').readAsBytesSync());
    expect(DateTime.tryParse(real.date), isNotNull);
    final f = PlaceFinder(PlaceCache(const []), lipas: real);
    final watch = Stopwatch()..start();
    await f.focus(60.9827, 25.6615); // Lahti
    await f.focus(60.17, 24.94); // Helsinki
    await f.focus(69.05, 20.8); // Käsivarsi
    // ignore: avoid_print
    print('lipas: ${f.places.length} paikkaa, ${watch.elapsedMilliseconds} ms');
    expect(f.places.length, greaterThan(3000));
    for (final p in f.places) {
      expect(placeGroup(p.kind, p.sport), isNotNull, reason: '${p.kind} ${p.sport}');
      expect(p.lat, inInclusiveRange(59, 71), reason: p.name);
      expect(p.lon, inInclusiveRange(18, 33), reason: p.name);
      // Lipaksen osoitekentässä on joskus sähköposti tai puhelinnumero: niitä ei julkaista.
      if (p.www.isNotEmpty) expect(p.www, matches(r'^https?://([\w\u00C0-\u017F-]+\.)+[^\W\d_]{2,}(:\d+)?([/?#]|$)'));
      expect(p.name, isNotEmpty);
      if (p is RoutePlace) expect(p.lines.every((l) => l.length > 1), isTrue, reason: p.name);
    }
    f.dispose();
  });
}
