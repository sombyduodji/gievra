import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treenipaivakirja/anim/figure.dart';
import 'package:treenipaivakirja/anim/motions.dart';

// Puhelimen "Poista animaatiot": liikkeen ohjeessa alku ja loppu vierekkäin, mikään ei liiku.
void main() {
  Widget app(bool still, {double width = 360, String? name}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: still),
      child: Center(
        child: SizedBox(
          width: width,
          child: Center(child: FigureAnimation(motion: exerciseMotions[name] ?? exerciseMotions.values.first)),
        ),
      ),
    ),
  );
  List<double> poses(WidgetTester tester) => [
    for (final p in tester.widgetList<CustomPaint>(find.byType(CustomPaint)))
      if (p.painter case final FigurePainter f) f.t,
  ];

  testWidgets('animaatiot poistettu: alku ja loppu paikallaan, mahtuu kapealle', (tester) async {
    for (final w in [250.0, 360.0, 800.0]) {
      await tester.pumpWidget(app(true, width: w));
      await tester.pumpAndSettle(); // ei jää odottamaan, jos mikään ei liiku
      expect(poses(tester), [0.0, 1.0]);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('väliasennot näkyvät, pidosta yksi kuva, kaikki mahtuvat', (tester) async {
    for (final (name, n) in [
      ('Lankku', 1),
      ('Kylkilankku', 1),
      ('Roikunta', 1),
      ('Seinäistunta', 1),
      ('Veneasento', 1),
      ('Burpee', 3),
      ('Rinnalleveto ja punnerrus', 3),
      ('Tuplakahvakuulatyöntö', 4),
      ('Turkkilainen ylösnousu', 5),
    ]) {
      for (final w in [250.0, 360.0, 800.0]) {
        await tester.pumpWidget(app(true, width: w, name: name));
        await tester.pumpAndSettle();
        expect(poses(tester), [for (var i = 0; i < n; i++) n == 1 ? 0.0 : i / (n - 1)], reason: name);
        expect(tester.takeException(), isNull, reason: '$name $w');
        final sizes = {
          for (final e in find.byType(CustomPaint).evaluate())
            if ((e.widget as CustomPaint).painter is FigurePainter) e.size,
        };
        expect(sizes, hasLength(1), reason: '$name $w: kuvat samankokoisia');
      }
    }
  });

  test('lähes liikkumattomat liikkeet ovat pitoja, muut eivät', () {
    final wrong = <String>[];
    for (final MapEntry(key: name, value: m) in exerciseMotions.entries) {
      var move = 0.0;
      final a = solve(m.at(0), m.anchor, front: m.front);
      for (final t in [.25, .5, .75, 1.0]) {
        final b = solve(m.at(t), m.anchor, front: m.front);
        for (final (p, q) in [
          (a.hip, b.hip),
          (a.shoulder, b.shoulder),
          (a.head, b.head),
          (a.knee, b.knee),
          (a.ankle, b.ankle),
          (a.knee2, b.knee2),
          (a.ankle2, b.ankle2),
          (a.elbow, b.elbow),
          (a.wrist, b.wrist),
          (a.elbow2, b.elbow2),
          (a.wrist2, b.wrist2),
        ]) {
          if ((p - q).distance > move) move = (p - q).distance;
        }
      }
      // Ranneliikkeissä ja olankohautuksessa liikkuu vain kämmen tai hartia.
      final still = move < .035 && m.start.palm == m.end.palm && m.start.shrug == m.end.shrug;
      if (still != m.hold) wrong.add('$name $move');
    }
    expect(wrong, isEmpty);
  });

  testWidgets('ruudunlukija: kuvalla on nimi, liikkuessa ja paikallaan', (tester) async {
    final h = tester.ensureSemantics();
    for (final still in [true, false]) {
      await tester.pumpWidget(app(still));
      expect(
        tester.getSemantics(find.byType(FigureAnimation)),
        matchesSemantics(label: 'Kuva liikkeestä', isImage: true),
      );
    }
    await tester.pumpWidget(const SizedBox());
    h.dispose();
  });

  testWidgets('asetuksen vaihto kesken pysäyttää ja käynnistää', (tester) async {
    await tester.pumpWidget(app(false));
    await tester.pump(const Duration(milliseconds: 700));
    final a = poses(tester).single;
    await tester.pump(const Duration(milliseconds: 300));
    expect(poses(tester).single, isNot(a));
    await tester.pumpWidget(app(true));
    await tester.pumpAndSettle();
    expect(poses(tester), [0.0, 1.0]);
    await tester.pumpWidget(app(false));
    final b = poses(tester).single;
    await tester.pump(const Duration(milliseconds: 300));
    expect(poses(tester).single, isNot(b));
    await tester.pumpWidget(const SizedBox());
  });
}
