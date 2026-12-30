import 'package:flutter_test/flutter_test.dart';
import 'package:treenipaivakirja/anim/figure.dart';
import 'package:treenipaivakirja/anim/motions.dart';
import 'package:treenipaivakirja/exercises.dart';

// Liikeanimaatioiden tarkistus (käyttäjä 30.12.: "check those are valid for all moves"): joka liikkeellä on animaatio,
// mikään ruumiinosa ei uppoa lattiaan eikä karkaa kuvasta, polvi ei taivu väärään suuntaan, kiinnitetyt kädet ja
// jalat pysyvät paikoillaan eikä mikään hyppää kesken liikkeen.

double _rel(double a) => (a + 540) % 360 - 180;

void main() {
  test('jokaisella valmiilla liikkeellä on animaatio', () {
    final all = exerciseCatalog.values.expand((l) => l).toSet();
    expect(all.where((e) => !exerciseMotions.containsKey(e)), isEmpty);
  });

  for (final MapEntry(key: name, value: m) in exerciseMotions.entries) {
    test('animaatio: $name', () {
      Joints? prev;
      final n = 60 * (m.mids.length + 1);
      for (var i = 0; i <= n; i++) {
        final t = i / n, p = m.at(t), j = solve(p, m.anchor, front: m.front);
        final points = {
          'pää': j.head,
          'lantio': j.hip,
          'polvi': j.knee,
          'polvi 2': j.knee2,
          'nilkka': j.ankle,
          'nilkka 2': j.ankle2,
          'kyynärpää': j.elbow,
          'kyynärpää 2': j.elbow2,
          'ranne': j.wrist,
          'ranne 2': j.wrist2,
        };
        for (final MapEntry(key: part, value: o) in points.entries) {
          final r = part == 'pää' ? .055 : 0.0;
          expect(o.dy + r, lessThan(.955), reason: '$part lattian alla, t=$t');
          final x = .5 + (o.dx - .5) * m.scale, y = .925 + (o.dy - .925) * m.scale;
          expect(x, inInclusiveRange(r * m.scale, 1 - r * m.scale), reason: '$part kuvan ulkopuolella, t=$t');
          expect(y, greaterThanOrEqualTo(r * m.scale), reason: '$part kuvan yläpuolella, t=$t');
        }
        if (!m.front) {
          for (final (th, sh) in [(p.thigh, p.shin), (p.thigh2 ?? p.thigh, p.shin2 ?? p.shin)]) {
            expect(_rel(th - sh), inInclusiveRange(-6, 155), reason: 'polvi taipuu väärin, t=$t');
          }
        }
        // Jalat pysyvät paikoillaan; kädet tarkistetaan ääriasennoissa (tanko kulkee välillä suorien käsien varassa).
        for (final (want, got) in [(p.ankle, j.ankle), (p.ankle2, j.ankle2)]) {
          if (want != null) expect((want - got).distance, lessThan(.012), reason: 'jalka liukuu, t=$t');
        }
        if (i == 0 || i == n) {
          for (final (want, got) in [(p.hand, j.wrist), (p.hand2, j.wrist2)]) {
            if (want != null) expect((want - got).distance, lessThan(.02), reason: 'käsi irti, t=$t');
          }
        }
        if (prev != null) {
          for (final (a, b) in [
            (prev.head, j.head),
            (prev.knee, j.knee),
            (prev.knee2, j.knee2),
            (prev.elbow, j.elbow),
            (prev.elbow2, j.elbow2),
            (prev.wrist, j.wrist),
            (prev.wrist2, j.wrist2),
          ]) {
            expect((a - b).distance, lessThan(.07), reason: 'hyppy, t=$t');
          }
        }
        prev = j;
      }
    });
  }
}
