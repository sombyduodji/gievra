import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/l10n.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/theme.dart';
import 'package:treenipaivakirja/ui/stats_screen.dart';

// Kehitys-välilehden ruudut (yötesti 2.12. Nothing): punainen laskupilleri ("↓ 2") ei leikkaudu tekstikoolla
// Normaali (1,15) tai suurella, ja yksi treeni / ennätys yksikössä ("1 treeni", ei "1 treeniä").
void main() {
  final today = dateOnly(DateTime.now());
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    store.workouts = [];
    debugSetCatalog('fi', const {});
  });

  Future<void> open(WidgetTester tester, double scale) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    final onError = FlutterError.onError;
    FlutterError.onError = (d) => d.toString().contains('overflowed') ? null : onError?.call(d);
    addTearDown(() => FlutterError.onError = onError);
    await tester.pumpWidget(
      MaterialApp(
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const StatsScreen(kind: 'all'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Workout w(int daysAgo) =>
      Workout(date: addDays(today, -daysAgo), title: 'A')
        ..exercises.add(ExerciseEntry('Takakyykky', [SetEntry(100, 5)]));

  for (final scale in [1.0, 1.15, 1.3, 2.0]) {
    testWidgets('Laskupilleri mahtuu ruutuun, tekstikoko $scale', (tester) async {
      // Tällä jaksolla 1 treeni, edellisellä 3 → "↓ 2".
      store.workouts = [w(2), w(35), w(40), w(45)];
      await open(tester, scale);
      // Treeni- ja sarjaruudussa kummassakin "↓ 2".
      expect(find.widgetWithText(RedNote, '↓ 2'), findsNWidgets(2));
      final pill = find.widgetWithText(RedNote, '↓ 2').first;
      // Pilleri ei ole korkeampi kuin sille varattu tila (ennen kiinteä 19 px, joka leikkasi alareunan).
      final box = find.ancestor(of: pill, matching: find.byType(SizedBox)).first;
      final pillRect = tester.getRect(pill), boxRect = tester.getRect(box);
      expect(pillRect.bottom, lessThanOrEqualTo(boxRect.bottom + 0.01));
      expect(pillRect.top, greaterThanOrEqualTo(boxRect.top - 0.01));
      // Ei pienennetty FittedBoxilla tavallisilla tekstikoilla: koko pilleri näkyy luonnollisessa koossa.
      final text = tester.getSize(find.text('↓ 2').first);
      expect(text.height, greaterThan(10 * scale));
    });
  }

  // Pelkkä sali (ei liikuntaa): ruudun nimi on "salitreeni(ä)".
  testWidgets('Yksi treeni ja yksi ennätys yksikössä', (tester) async {
    // Aiempi 100 × 5 edellisellä jaksolla, nyt 110 × 5: yksi ennätys.
    store.workouts = [
      w(40),
      Workout(date: addDays(today, -2), title: 'A')
        ..exercises.add(ExerciseEntry('Takakyykky', [SetEntry(110, 5)..pr = true])),
    ];
    await open(tester, 1.0);
    expect(find.text('salitreeni'), findsOneWidget);
    expect(find.text('salitreeniä'), findsNothing);
    expect(find.text('ennätys'), findsOneWidget);
    expect(find.text('ennätystä'), findsNothing);
  });

  testWidgets('Kaksi treeniä monikossa', (tester) async {
    store.workouts = [w(2), w(3)];
    await open(tester, 1.0);
    expect(find.text('salitreeniä'), findsOneWidget);
    expect(find.text('salitreeni'), findsNothing);
  });

  testWidgets('Sali ja liikunta: "1 treeni"', (tester) async {
    store.workouts = [w(2), Workout(date: addDays(today, -40), title: 'Juoksu', activity: 'Juoksu', minutes: 30)];
    await open(tester, 1.0);
    expect(find.text('treeni'), findsOneWidget);
    expect(find.text('treeniä'), findsNothing);
  });
}
