import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treenipaivakirja/program_check.dart';
import 'package:treenipaivakirja/ui/muscle_map.dart';

// Lihaskartta (26.12.): piirroksen lihakset vastaavat viikon kuorman lihaksia, napautus kertoo sarjat.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('piirros: tunnetut lihakset, kaikki viikon kuorman lihakset löytyvät', () async {
    final (front, back) = await loadBody();
    final drawn = {...front.muscles, ...back.muscles};
    expect(drawn.difference(muscleNames.toSet()), isEmpty);
    // Olkapää ja selkä näkyvät osina, muut omina alueinaan.
    final counted = {
      ...slotMuscles.values.expand((m) => m.keys),
      ...slotSubMuscles.values.expand((m) => m.keys),
      ...infoMuscles,
    }.difference({'olkapää', 'selkä', 'takaolka'});
    expect(counted.difference(drawn), isEmpty);
    for (final s in [front, back]) {
      for (final (m, p) in s.shapes) {
        final b = p.getBounds();
        expect(b.isEmpty, isFalse, reason: m);
        expect((Offset.zero & s.size).inflate(2).contains(b.topLeft), isTrue, reason: m);
        expect((Offset.zero & s.size).inflate(2).contains(b.bottomRight), isTrue, reason: m);
      }
    }
  });

  test('osuma: rinta, vatsa, alaselkä, pakara; kehon vieressä ei mitään', () async {
    final (front, back) = await loadBody();
    expect(front.hit(const Offset(220, 250)), 'rinta');
    expect(front.hit(const Offset(270, 370)), 'vatsa');
    expect(back.hit(const Offset(298, 450)), 'alaselkä');
    expect(back.hit(const Offset(240, 560)), 'pakara');
    expect(back.hit(const Offset(280, 270)), 'yläselkä', reason: 'epäkkään alaosa');
    expect(front.hit(const Offset(185, 215)), 'etuolkapää');
    expect(front.hit(const Offset(148, 207)), 'sivuolkapää');
    expect(front.hit(const Offset(30, 60)), isNull);
  });

  test('tasot', () {
    expect([0.0, .5, 4.5, 5.0, 9.5, 10.0].map(plannedStep), [0, 1, 1, 2, 2, 3]);
    expect(
      [
        (0.0, 8.0),
        (3.0, 8.0),
        (4.0, 8.0),
        (8.0, 8.0),
        (9.0, 8.0),
        (2.0, 0.0),
        (0.0, 0.0),
      ].map((x) => doneStep(x.$1, x.$2)),
      [0, 1, 2, 3, 3, 3, 0],
    );
  });

  testWidgets('napautus näyttää tehdyt ja suunnitellut sarjat, valinta vaihtaa suunniteltuun', (tester) async {
    await tester.runAsync(loadBody);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MuscleMap(planned: {'rinta': 10}, done: {'rinta': 4.5}, doneLabel: 'toteutunut tällä viikolla'),
          ),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    expect(find.text('Napauta lihasta, niin näet sen sarjat.'), findsOneWidget);
    expect(find.text('alle puolet'), findsOneWidget);
    final paint = find.descendant(of: find.byType(MuscleMap), matching: find.byType(RepaintBoundary)).first;
    final r = tester.getRect(paint);
    await tester.tapAt(r.topLeft + const Offset(220, 250) * (r.height / 1137));
    await tester.pump();
    expect(find.text('rinta: 4,5 / 10 sarjaa'), findsOneWidget);
    await tester.tap(find.text('suunniteltu'));
    await tester.pump();
    expect(find.text('alle 5 sarjaa'), findsOneWidget);
    expect(find.textContaining('Ryan Graves, CC BY 4.0'), findsOneWidget, reason: 'lisenssi vaatii tekijän');
    expect(tester.takeException(), isNull);
  });
}
