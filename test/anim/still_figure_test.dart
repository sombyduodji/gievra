import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treenipaivakirja/anim/figure.dart';
import 'package:treenipaivakirja/anim/motions.dart';

// Puhelimen "Poista animaatiot": liikkeen ohjeessa alku ja loppu vierekkäin, mikään ei liiku.
void main() {
  Widget app(bool still, {double width = 360}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: still),
      child: Center(
        child: SizedBox(
          width: width,
          child: Center(child: FigureAnimation(motion: exerciseMotions.values.first)),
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
