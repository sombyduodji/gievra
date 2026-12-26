import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'places.dart';

// Suomen liikuntapaikat ja -reitit sovelluksen mukana (käyttäjä 26.12.): Lipas, Jyväskylän yliopisto, CC BY 4.0.
// Toimii ilman ladattua karttaa ja verkkoa. Tiedosto ja sen muoto: tools/lipas_data.py.

class LipasData {
  final Uint8List _bytes;
  final int _start;
  final Map<String, dynamic> _cells;

  /// Päivä, jolloin tiedot haettiin rekisteristä (vvvv-kk-pp).
  final String date;
  LipasData._(this._bytes, this._start, this._cells, this.date);

  static const _cellLat = .25, _cellLon = .5;

  /// Testeissä oma aineisto sovelluksen mukana tulevan tilalle.
  @visibleForTesting
  static LipasData? override;

  static Future<LipasData?> load() async {
    if (override != null) return override;
    try {
      final d = await rootBundle.load('assets/lipas/lipas.bin');
      return LipasData.parse(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes));
    } catch (_) {
      return null; // kartta toimii ilman
    }
  }

  factory LipasData.parse(Uint8List b) {
    if (b.length < 8 || String.fromCharCodes(b, 0, 4) != 'GLP1') throw const FormatException('GLP1');
    final n = ByteData.sublistView(b, 4, 8).getUint32(0, Endian.little);
    final head = jsonDecode(utf8.decode(Uint8List.sublistView(b, 8, 8 + n))) as Map<String, dynamic>;
    return LipasData._(b, 8 + n, head['cells'] as Map<String, dynamic>, head['date'] as String);
  }

  /// Ruudut, jotka ovat enintään [km] päässä pisteestä.
  Iterable<String> cellsNear(double lat, double lon, double km) sync* {
    final dy = km / 110.574, dx = km / (111.32 * math.cos(lat.clamp(-85, 85) * math.pi / 180));
    for (var y = ((lat - dy) / _cellLat).floor(); y <= ((lat + dy) / _cellLat).floor(); y++) {
      for (var x = ((lon - dx) / _cellLon).floor(); x <= ((lon + dx) / _cellLon).floor(); x++) {
        if (_cells.containsKey('$y,$x')) yield '$y,$x';
      }
    }
  }

  List<String> _rows(String cell) {
    final at = _cells[cell] as List?;
    if (at == null) return const [];
    final from = _start + (at[0] as int);
    final raw = ZLibDecoder(raw: true).convert(Uint8List.sublistView(_bytes, from, from + (at[1] as int)));
    return utf8.decode(raw).split('\n');
  }

  /// Ruudun paikat ja sen läpi kulkevat reitit.
  List<MapPlace> cell(String cell) {
    final out = <MapPlace>[], elsewhere = <String, Set<String>>{};
    for (final row in _rows(cell)) {
      final f = row.split('\t');
      switch (f[0]) {
        case 'P' when f.length == 7:
          out.add(MapPlace(f[1], f[5], int.parse(f[3]) / 1e5, int.parse(f[4]) / 1e5, f[2], f[6]));
        case 'L' when f.length == 7:
          out.add(_route(f));
        case 'R' when f.length == 3:
          (elsewhere[f[1]] ??= {}).add(f[2]);
      }
    }
    for (final MapEntry(key: home, value: ids) in elsewhere.entries) {
      for (final row in _rows(home)) {
        if (!row.startsWith('L\t')) continue;
        final f = row.split('\t');
        if (f.length == 7 && ids.contains(f[1])) out.add(_route(f));
      }
    }
    return out;
  }

  static RoutePlace _route(List<String> f) =>
      RoutePlace(f[1], f[2], f[4], [for (final l in f[6].split(' ')) _polyline(l)], int.parse(f[3]), f[5]);

  /// Google-polyline, tarkkuus 1/20000 astetta (noin 5 m).
  static List<(double, double)> _polyline(String s) {
    final out = <(double, double)>[];
    var p = 0, lat = 0, lon = 0;
    int next() {
      var v = 0, shift = 0, c = 0;
      do {
        c = s.codeUnitAt(p++) - 63;
        v |= (c & 0x1f) << shift;
        shift += 5;
      } while (c >= 0x20);
      return v.isOdd ? ~(v >> 1) : v >> 1;
    }

    while (p < s.length) {
      lat += next();
      lon += next();
      out.add((lat / 2e4, lon / 2e4));
    }
    return out;
  }
}
