import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treenipaivakirja/ui/landscape.dart';

/// Tähti osui etusivulla otsikon B-kirjaimeen ja ?-painikkeeseen (30.12.): tähdet kuuluvat otsikon yläpuolelle.
void main() {
  test('Tähdet ovat vapaalla taivaalla otsikon yläpuolella, myös kun otsikko on korkea', () {
    for (final top in [24.0, 45.0, 64.0]) {
      for (final h in [110.0, 237.0, 340.0]) {
        for (final low in [false, true]) {
          final p = LandscapePainter(true, low: low, clear: top);
          final stars = p.stars(Size(411, h));
          expect(stars, hasLength(7));
          for (final o in stars) {
            expect(o.dy, inInclusiveRange(2, top - 2), reason: 'yläreuna $top, korkeus $h');
          }
        }
      }
    }
    expect(const LandscapePainter(true, clear: 4).stars(const Size(800, 120)), isEmpty, reason: 'ei tilaa taivaalle');
  });
}
