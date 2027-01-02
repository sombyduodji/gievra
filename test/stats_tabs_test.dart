import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/program.dart';
import 'package:treenipaivakirja/ui/stats_screen.dart';

// Keksityt treenit (ei oikeita tietoja).
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => store.workouts = []);

  testWidgets('Tilastojen välilehdet: Viikko, Kehitys, Ennätykset ja Kalenteri; ennätys arvioituna maksimina', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    final today = DateTime.now();
    final d = DateTime(today.year, today.month, today.day);
    store.workouts = [
      Workout(
        date: d,
        title: 'Koko keho A',
        exercises: [
          ExerciseEntry('Takakyykky', [SetEntry(100, 5), SetEntry(90, 8)]),
        ],
      )..minutes = 50,
      Workout(
        date: d.subtract(const Duration(days: 60)),
        title: 'Koko keho A',
        exercises: [
          ExerciseEntry('Takakyykky', [SetEntry(80, 5)]),
        ],
      )..minutes = 45,
    ];
    await tester.pumpWidget(const MaterialApp(home: StatsScreen()));
    await tester.pumpAndSettle();
    for (final l in ['Viikko', 'Kehitys', 'Ennätykset', 'Kalenteri']) {
      expect(find.text(l), findsOneWidget, reason: l);
    }
    // Viikko: tämän viikon treeni ja sarjat.
    expect(find.text('Tämä viikko'), findsOneWidget);
    expect(find.text('Koko keho A'), findsOneWidget);
    expect(find.text('2'), findsOneWidget); // sarjaa
    // Edellinen viikko ja takaisin.
    await tester.tap(find.byKey(const ValueKey('weekPrev')));
    await tester.pumpAndSettle();
    // Mennyt viikko ei ole "tämä viikko" (yötesti 23.11.).
    expect(find.text('Ei treenejä.'), findsOneWidget);
    expect(find.textContaining('tällä viikolla'), findsNothing);

    // Ennätykset: paras arvio 100 × 5 → 117 kg (Epley), uusi-merkki; napautus näyttää kerrat.
    await tester.tap(find.text('Ennätykset'));
    await tester.pumpAndSettle();
    expect(find.text('117 kg'), findsOneWidget);
    // Kortti (23.11.): painavin nosto 100 kg × 5 ja arvio nyt 117 kg, molemmat uusia ennätyksiä (ennen 80 kg).
    expect(
      find.descendant(of: find.byKey(const ValueKey('recordHeavy_Takakyykky')), matching: find.text('100 kg')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(const ValueKey('recordNow_Takakyykky')), matching: find.text('117 kg')),
      findsOneWidget,
    );
    expect(find.text('uusi'), findsNWidgets(2));
    // Suuri teksti: laatikko loppuu sisällön alle (2.1.2027: puolet laatikosta oli tyhjää). Pienennetyn luvun verran saa
    // jäädä väliä.
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await tester.pumpAndSettle();
    final gaps = [
      for (final k in ['recordHeavy_Takakyykky', 'recordNow_Takakyykky'])
        tester.getBottomLeft(find.byKey(ValueKey(k))).dy -
            tester
                .widgetList<Text>(find.descendant(of: find.byKey(ValueKey(k)), matching: find.byType(Text)))
                .map((w) => tester.getBottomLeft(find.byWidget(w)).dy)
                .reduce((a, b) => a > b ? a : b),
    ];
    expect(gaps.reduce((a, b) => a < b ? a : b), lessThan(45), reason: '$gaps');
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('record_Takakyykky')));
    await tester.pumpAndSettle();
    expect(find.text('Paras sarja joka kerralta'), findsOneWidget);
    expect(find.text('🏆'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Viikon kuorman selite: tämä viikko ja mennyt viikko (yötesti 23.11.)', (tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    final old = settings.program;
    addTearDown(() => settings.program = old);
    settings.program = generateProgram(goal: 'kunto', experience: 'keski', days: 3, minutes: 60, injuries: const []);
    await tester.pumpWidget(const MaterialApp(home: StatsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('toteutunut tällä viikolla'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('weekPrev')));
    await tester.pumpAndSettle();
    expect(find.text('toteutunut'), findsWidgets);
    expect(find.textContaining('tällä viikolla'), findsNothing);
  });
}
