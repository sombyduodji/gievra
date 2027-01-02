import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/l10n.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/program.dart';
import 'package:treenipaivakirja/rest.dart';
import 'package:treenipaivakirja/superset.dart';
import 'package:treenipaivakirja/theme.dart';
import 'package:treenipaivakirja/ui/set_logger.dart';
import 'package:treenipaivakirja/ui/workout.dart';

// Supersarja yhdellä sivulla (luonnos B, 1.1.2027). Keksityt treenit.
const a = 'Reiden ojennus', b = 'Reiden koukistus';

Workout legs() =>
    Workout(
        date: dateOnly(DateTime.now()),
        title: 'Jalat',
        exercises: [
          ExerciseEntry(a, [SetEntry(40, 6)]),
          ExerciseEntry(b, [SetEntry(35, 8)]),
        ],
      )
      ..supersets = [
        [a, b],
      ];

Future<void> open(WidgetTester tester, Workout w) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.4;
  addTearDown(tester.view.reset);
  addTearDown(rest.stop);
  await tester.pumpWidget(MaterialApp(home: WorkoutScreen(workout: w)));
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('supersetContinue')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

List<SetEntry> sets(Workout w, String n) =>
    w.exercises.where((e) => e.name == n).firstOrNull?.sets ?? const <SetEntry>[];

Finder opened(String n) => find.byKey(ValueKey('logger_$n'));

void main() {
  setUpAll(() async {
    // Oikeat kirjaimet: testien oletusfontti on paljon leveämpi ja antaisi turhia ylivuotoja.
    final root =
        '${Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/sdk/flutter'}'
        '/bin/cache/artifacts/material_fonts';
    final l = FontLoader('Roboto');
    for (final f in ['Regular', 'Medium', 'Bold', 'Black']) {
      l.addFont(Future.value(File('$root/Roboto-$f.ttf').readAsBytesSync().buffer.asByteData()));
    }
    await l.load();
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await settings.load();
    store.workouts = [];
    rest.stop();
    rest.closedAt = null;
    settings.restTimer = true;
    SetLoggerScreen.repeatGuard = Duration.zero;
  });
  tearDown(() => SetLoggerScreen.repeatGuard = const Duration(milliseconds: 600));

  test('Pudotussarja ei ole oma kierros', () {
    final w = legs();
    w.exercises.first.sets.add(SetEntry(30, 8, kind: dropSet));
    expect(supersetCount(w, a), 1);
    expect(supersetRound(w, w.supersets.first), 2);
    expect(supersetNext(w, b), (a, true), reason: 'seuraava kierros alkaa ensimmäisestä liikkeestä');
  });

  test('Ohjelman ulkopuolinen jäsen ja lisäkierros', () {
    final g = [a, b];
    int? plan(String n) => n == a ? 3 : null;
    expect(supersetPlan(g, plan)(b), 3);
    expect(supersetPlan(g, (_) => null)(b), isNull);
    addSupersetRound(g);
    expect(supersetPlan(g, plan)(a), 4);
  });

  testWidgets('Tallennus avaa seuraavan liikkeen samalla sivulla, tauko vasta kierroksen jälkeen', (tester) async {
    final w = legs();
    await open(tester, w);
    expect(opened(a), findsOneWidget);
    expect(find.text('Kierros 2'), findsOneWidget);
    expect(find.textContaining('Seuraavaksi: 35 kg × 8'), findsOneWidget);
    await tester.tap(find.text('Muutama'));
    await settle(tester);
    expect(sets(w, a).length, 2);
    expect(opened(b), findsOneWidget);
    expect(rest.running, isFalse, reason: 'kierros kesken');
    await tester.tap(find.text('Muutama'));
    await settle(tester);
    expect(sets(w, b).length, 2);
    expect(opened(a), findsOneWidget);
    expect(rest.running, isTrue, reason: 'kierros valmis');
    expect(find.text('Kierros 3'), findsOneWidget);
    // Lopetus ja lisäkierros.
    rest.stop();
    rest.closedAt = null; // palkin sulkeutumisen napautussuoja
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('supersetFinish')));
    await tester.tap(find.byKey(const ValueKey('supersetFinish')));
    await settle(tester);
    expect(find.text('Supersarja A valmis'), findsOneWidget);
    expect(w.doneMoves, {a, b});
    await tester.tap(find.byKey(const ValueKey('supersetMore')));
    await settle(tester);
    expect(opened(a), findsOneWidget);
    expect(w.doneMoves, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tuplanapautus ei tallenna sarjaa seuraavaan liikkeeseen', (tester) async {
    // Pitkä väli: kuormitetulla koneella napautusten välissä voi kulua oikeaa aikaa yli sekunti.
    SetLoggerScreen.repeatGuard = const Duration(minutes: 1);
    final w = legs();
    await open(tester, w);
    await tester.tap(find.text('Muutama'));
    await tester.pump();
    await tester.tap(find.text('Muutama'));
    await settle(tester);
    expect(sets(w, a).length, 2);
    expect(sets(w, b).length, 1);
    expect(opened(b), findsOneWidget);
  });

  testWidgets('Pudotussarja pysyy samassa liikkeessä, keltainen painike jatkaa', (tester) async {
    final w = legs();
    w.exercises.first.sets.add(SetEntry(40, 6));
    await open(tester, w);
    expect(opened(b), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('superset_$a')));
    await settle(tester);
    await tester.ensureVisible(find.text('Pudotus'));
    await tester.tap(find.text('Pudotus'));
    await settle(tester);
    await tester.tap(find.text('Muutama'));
    await settle(tester);
    expect(sets(w, a).last.kind, dropSet);
    expect(opened(a), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('supersetNext')));
    await tester.tap(find.byKey(const ValueKey('supersetNext')));
    await settle(tester);
    expect(opened(b), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('superset_$a')));
    await settle(tester);
    expect(
      find.textContaining(RegExp(r'^40'), findRichText: true),
      findsWidgets,
      reason: 'seuraava sarja täydellä painolla',
    );
  });

  testWidgets('Kynä korjaa toisen liikkeen viimeisen sarjan', (tester) async {
    final w = legs();
    await open(tester, w);
    await tester.tap(find.byTooltip('Korjaa sarja 1'));
    await settle(tester);
    expect(find.text('Korjaa sarja 1'), findsWidgets);
    await tester.ensureVisible(find.text('Poista'));
    await tester.tap(find.text('Poista'));
    await settle(tester);
    expect(sets(w, b), isEmpty);
    expect(opened(a), findsOneWidget);
  });

  testWidgets('Supersarja näkyy ennen ensimmäistä sarjaa', (tester) async {
    final w = Workout(date: dateOnly(DateTime.now()), title: 'Vapaa treeni')
      ..supersets = [
        [a, b],
      ];
    await open(tester, w);
    expect(opened(a), findsOneWidget);
    await tester.tap(find.text('Muutama'));
    await settle(tester);
    expect(opened(b), findsOneWidget);
    expect(sets(w, a).length, 1);
    await tester.pageBack();
    await settle(tester);
    expect(find.textContaining('Jatka: $b'), findsOneWidget);
    expect(w.exercises.length, 1, reason: 'tyhjä liike ei jää treeniin');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Liikkeen lisäys kesken supersarjan: treenin muu liike mukaan kiertoon', (tester) async {
    final w = legs();
    w.exercises.add(ExerciseEntry('Jalkaprässi', [SetEntry(120, 10)]));
    await open(tester, w);
    await tester.ensureVisible(find.byKey(const ValueKey('supersetAdd')));
    await tester.tap(find.byKey(const ValueKey('supersetAdd')));
    await settle(tester);
    await tester.tap(find.text('Jalkaprässi').last);
    await settle(tester);
    await tester.tap(find.text('Yhdistä (3)'));
    await settle(tester);
    expect(w.supersets.single, [a, b, 'Jalkaprässi']);
    expect(find.text('Kiertoharjoittelu A'), findsOneWidget);
    expect(opened(a), findsOneWidget);
  });

  testWidgets('Pudotussarja ei täytä ohjelman tavoitetta supersarjassa', (tester) async {
    final day = PlanDay('A', [
      PlanItem(a, slotOf(a), 2, 8, 8, '1–2', 120),
      PlanItem(b, slotOf(b), 2, 8, 8, '1–2', 120),
    ]);
    settings.program = Program(
      goal: 'voima',
      experience: 'keski',
      days: 1,
      minutes: 60,
      start: DateTime(2026, 11, 2),
      deloadEvery: 0,
      plan: [day],
    );
    addTearDown(() => settings.program = null);
    final w = legs();
    w.exercises.first.sets.add(SetEntry(30, 8, kind: dropSet));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.4;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: WorkoutScreen(workout: w, planDay: day),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('supersetContinue')));
    await settle(tester);
    expect(opened(a), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('2/2'), findsNothing);
  });

  testWidgets('Ohjelman vaihtoehto kysytään ennen supersarjaa ja tulee sen jäseneksi', (tester) async {
    const alt = 'Kapea penkki', bench = 'Penkkipunnerrus';
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.4;
    addTearDown(tester.view.reset);
    final day = PlanDay('A', [
      PlanItem(bench, slotOf(bench), 3, 5, 5, '1–2', 180, alts: [alt]),
      PlanItem(b, slotOf(b), 3, 8, 8, '1–2', 120),
    ]);
    final w = Workout(date: dateOnly(DateTime.now()), title: 'A')
      ..supersets = [
        [bench, b],
      ];
    await tester.pumpWidget(
      MaterialApp(
        home: WorkoutScreen(workout: w, planDay: day),
      ),
    );
    await tester.pump();
    // Peruutus ei avaa supersarjaa eikä muuta sitä.
    await tester.tap(find.byKey(const ValueKey('supersetContinue')));
    await settle(tester);
    expect(find.text('Minkä teet tänään?'), findsOneWidget);
    await tester.tapAt(const Offset(200, 40));
    await settle(tester);
    expect(find.byType(SetLoggerScreen), findsNothing);
    expect(w.supersets.single, [bench, b]);
    await tester.tap(find.byKey(const ValueKey('supersetContinue')));
    await settle(tester);
    await tester.tap(find.text(alt).last);
    await settle(tester);
    expect(w.supersets.single, [alt, b]);
    expect(opened(alt), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Vammatilan vaihto korvaa liikkeen supersarjassa', (tester) async {
    settings.injuries = ['alaselka'];
    addTearDown(() => settings.injuries = []);
    final w = Workout(date: dateOnly(DateTime.now()), title: 'Vapaa treeni')
      ..supersets = [
        ['Maastaveto', b],
      ];
    await open(tester, w);
    expect(opened('Maastaveto'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('injuryPick')));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'lantionnosto');
    await settle(tester);
    await tester.tap(find.text('Lantionnosto').first);
    await settle(tester);
    expect(w.supersets.single, ['Lantionnosto', b]);
    expect(opened('Lantionnosto'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sovellus sulkeutuu kesken supersarjan: jatko samasta kohdasta', (tester) async {
    final w = legs();
    await open(tester, w);
    await tester.tap(find.text('Muutama'));
    await settle(tester);
    expect(opened(b), findsOneWidget);
    // Android sulki sovelluksen: sama treeni luetaan tiedostosta.
    final again = parseWorkout(workoutToMarkdown(w));
    await tester.pumpWidget(const SizedBox());
    await open(tester, again);
    expect(again.supersets, [
      [a, b],
    ]);
    expect(opened(b), findsOneWidget, reason: 'kierroksen toinen liike on tekemättä');
    await tester.tap(find.text('Muutama'));
    await settle(tester);
    expect((sets(again, a).length, sets(again, b).length), (2, 2));
    expect(opened(a), findsOneWidget);
    rest.stop();
    await settle(tester);
  });

  const five = [a, b, 'Penkkipunnerrus', 'Takakyykky', 'Ylätalja'];
  Workout circuit() =>
      Workout(
          date: dateOnly(DateTime.now()),
          title: 'Kierto',
          exercises: [
            for (final n in five) ExerciseEntry(n, [SetEntry(20, 10)]),
          ],
        )
        ..supersets = [
          [...five],
        ];

  testWidgets('Viiden liikkeen kierto: järjestys, tauko vain kierroksen lopussa', (tester) async {
    final w = circuit();
    await open(tester, w);
    for (var round = 2; round <= 4; round++) {
      for (final n in five) {
        expect(opened(n), findsOneWidget, reason: 'kierros $round: $n');
        await tester.ensureVisible(find.text('Muutama'));
        await tester.pump();
        await tester.tap(find.text('Muutama'));
        await settle(tester);
        expect(sets(w, n).length, round);
        expect(rest.running, n == five.last, reason: 'kierros $round: $n');
      }
      rest.stop();
      rest.closedAt = null;
      await settle(tester);
    }
    expect(tester.takeException(), isNull);
  });

  for (final (lang, scale, width) in [('fi', 1.0, 360.0), ('fi', 2.0, 320.0), ('en', 2.0, 320.0), ('se', 2.0, 320.0)]) {
    testWidgets('Sarjan korjaus: Poista, Peruuta ja Tallenna mahtuvat ($lang, teksti $scale, $width dp)', (
      tester,
    ) async {
      debugSetCatalog(lang, lang == 'fi' ? const {} : parsePo(File('assets/l10n/$lang.po').readAsStringSync()));
      addTearDown(() => debugSetCatalog('fi', const {}));
      tester.view.physicalSize = Size(width, 700);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 40);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Builder(
            builder: (c) => Scaffold(
              body: TextButton(
                onPressed: () => editSavedSet(c, ExerciseEntry(a, [SetEntry(40, 6)]), 0, DateTime(2026, 11, 12), 1),
                child: const Text('avaa'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('avaa'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byType(BottomSheet)).top, greaterThanOrEqualTo(40), reason: 'ei tilarivin alle');
      await tester.ensureVisible(find.text(t('Tallenna')).last);
      await tester.pumpAndSettle();
      final row = [
        for (final s in ['Poista', 'Peruuta', 'Tallenna']) tester.getRect(find.text(t(s)).last),
      ];
      for (final r in row) {
        expect(r.width, greaterThan(20));
        expect(r.left >= 18 && r.right <= width - 18, isTrue, reason: '$r');
      }
      if (scale == 1) {
        expect(row[0].center.dy, moreOrLessEquals(row[2].center.dy, epsilon: 2), reason: 'samalla rivillä');
        expect(row[2].right, greaterThan(width - 50), reason: 'Tallenna oikeassa reunassa');
      }
    });
  }

  // Satunnaisia nopeita napautuksia, vierityksiä ja paluita: ei poikkeuksia, ylivuotoja eikä hukattuja sarjoja.
  for (final (lang, scale, size, seed) in [
    ('fi', 1.0, const Size(390, 844), 1),
    ('en', 1.3, const Size(360, 760), 2),
    ('se', 2.0, const Size(360, 760), 3),
    ('se', 1.3, const Size(320, 640), 4),
    ('fi', 1.0, const Size(850, 390), 5),
    ('en', 2.0, const Size(600, 960), 6),
  ]) {
    testWidgets('Satunnaisnapautukset: $lang, teksti $scale, $size', (tester) async {
      SetLoggerScreen.repeatGuard = const Duration(milliseconds: 600);
      debugSetCatalog(lang, lang == 'fi' ? const {} : parsePo(File('assets/l10n/$lang.po').readAsStringSync()));
      addTearDown(() => debugSetCatalog('fi', const {}));
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      addTearDown(rest.stop);
      final w = circuit(), r = Random(seed);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: WorkoutScreen(workout: w),
        ),
      );
      await tester.pump();
      var least = 5, logged = 0;
      for (var i = 0; i < 400; i++) {
        if (find.byType(WorkoutScreen, skipOffstage: false).evaluate().isEmpty) break;
        final cont = find.byKey(const ValueKey('supersetContinue')).hitTestable();
        final at = Offset(r.nextDouble() * size.width, 60 + r.nextDouble() * (size.height - 70));
        if (cont.evaluate().isNotEmpty && r.nextBool()) {
          await tester.tap(cont);
        } else if (r.nextInt(8) == 0) {
          await tester.dragFrom(at, Offset(0, r.nextDouble() * 400 - 200));
        } else {
          await tester.tapAt(at);
        }
        await tester.pump(Duration(milliseconds: r.nextInt(300)));
        if (r.nextInt(3) == 0) await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull, reason: 'askel $i kohdassa $at');
        final n = w.exercises.fold(0, (x, e) => x + e.sets.length);
        if (n > least) logged += n - least;
        least = n;
        // Tiedostoon kirjoitettu treeni luetaan takaisin samana.
        if (i % 50 == 0) {
          final back = parseWorkout(workoutToMarkdown(w));
          expect(back.exercises.fold(0, (x, e) => x + e.sets.length), n);
        }
      }
      printOnFailure('sarjoja lisätty $logged');
      rest.stop();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
      rest.stop();
      expect(tester.takeException(), isNull);
    });
  }
}
