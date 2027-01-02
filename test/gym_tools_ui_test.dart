import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/exercises.dart';
import 'package:treenipaivakirja/l10n.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/plates.dart';
import 'package:treenipaivakirja/program.dart';
import 'package:treenipaivakirja/progression.dart';
import 'package:treenipaivakirja/rest.dart';
import 'package:treenipaivakirja/ui/plate_sheet.dart';
import 'package:treenipaivakirja/ui/set_logger.dart';
import 'package:treenipaivakirja/ui/workout.dart';

// Uusien salityökalujen käyttöliittymä: levylaskuri, prosentit, pudotus/AMRAP, supersarjojen luonti, kielet.
// Keksityt treenit ja painot.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store.workouts = [];
    settings
      ..program = null
      ..pauses = []
      ..plates = [...defaultPlates]
      ..barKg = defaultBarKg
      ..weightStep = 2.5
      ..restTimer = false;
    debugSetCatalog('fi', const {});
  });

  Future<void> tall(WidgetTester tester, {double width = 1080}) async {
    tester.view.physicalSize = Size(width, 7000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<ExerciseEntry> logger(WidgetTester tester, String name, {List<SetEntry>? sets}) async {
    final e = ExerciseEntry(name, sets);
    await tester.pumpWidget(
      MaterialApp(
        home: SetLoggerScreen(date: DateTime(2026, 11, 12), entry: e, onChanged: () async {}),
      ),
    );
    await tester.pump();
    return e;
  }

  test('Omat levyt ja tanko tallentuvat asetuksiin', () {
    settings.setPlates([20, 10, 5, 1.25], 15);
    final md = settings.settingsToMarkdown();
    expect(md, contains('plates: 20; 10; 5; 1,25'));
    expect(md, contains('bar: 15'));
    settings
      ..plates = [...defaultPlates]
      ..barKg = 20;
    settings.applyMarkdown(md);
    expect(settings.plates, [20, 10, 5, 1.25]);
    expect(settings.barKg, 15);
  });

  testWidgets(
    'Sarjan kirjaus tiiviisti: yksi tietokortti, paino ja toistot vierekkäin, ohje ja mittaustapa ?-painikkeesta',
    (tester) async {
      await tall(tester);
      store.workouts = [
        Workout(
          date: DateTime(2026, 11, 9),
          exercises: [
            ExerciseEntry('Penkkipunnerrus', [SetEntry(60, 8), SetEntry(60, 8), SetEntry(62.5, 7)]),
          ],
        ),
      ];
      await logger(tester, 'Penkkipunnerrus');
      // Edellinen kerta ja ehdotus samassa kortissa; Näin teet ei vie tilaa ylhäällä.
      expect(find.byKey(const ValueKey('lastRow')), findsOneWidget);
      expect(find.textContaining('Työsarjat', findRichText: true), findsOneWidget);
      expect(find.text('NÄIN TEET'), findsNothing);
      // Paino ja toistot samalla rivillä.
      final w = tester.getCenter(find.text('PAINO'));
      final r = tester.getCenter(find.text('TOISTOT'));
      expect((w.dy - r.dy).abs(), lessThan(1));
      expect(r.dx, greaterThan(w.dx));
      // Lisätiedot kortin napautuksella.
      await tester.tap(find.byKey(const ValueKey('lastRow')));
      await tester.pump();
      expect(find.byIcon(Icons.expand_less), findsOneWidget);
      // Ohje ja mittaustapa.
      await tester.tap(find.byTooltip('Ohje ja mittaustapa'));
      for (var k = 0; k < 6; k++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('NÄIN TEET'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Sekunnit'));
      for (var k = 0; k < 6; k++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(measureOf('Penkkipunnerrus'), Measure.seconds);
      Navigator.of(tester.element(find.byType(SetLoggerScreen))).pop();
      for (var k = 0; k < 6; k++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('SEKUNNIT'), findsOneWidget);
      settings.setMeasure('Penkkipunnerrus', Measure.reps);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Ei Tallenna vastaamatta -painiketta; tallentamaton sarja: ilmoitus ennen liikkeen valmistumista', (
    tester,
  ) async {
    SetLoggerScreen.repeatGuard = Duration.zero;
    addTearDown(() => SetLoggerScreen.repeatGuard = const Duration(milliseconds: 600));
    await tall(tester);
    final e = await logger(tester, 'Penkkipunnerrus');
    expect(find.text('Tallenna vastaamatta'), findsNothing);
    // Ei sarjoja: ilmoitus, OK palaa kirjaukseen.
    await tester.tap(find.text('Merkitse liike valmiiksi'));
    await tester.pumpAndSettle();
    expect(find.text('Viimeistä sarjaa ei ole tallennettu'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.byType(SetLoggerScreen), findsOneWidget);
    // Tallennus vastaamalla, sitten painon muutos ilman tallennusta: taas ilmoitus.
    await tester.tap(find.text('Muutama'));
    await tester.pump();
    expect(e.sets, hasLength(1));
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pump();
    await tester.tap(find.text('Merkitse liike valmiiksi'));
    await tester.pumpAndSettle();
    expect(find.text('Viimeistä sarjaa ei ole tallennettu'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(e.sets, hasLength(1), reason: 'ei tallennettu ilman vastausta');
    // Umpikujaton: Merkitse silti sulkee kirjauksen ilman ylimääräistä sarjaa.
    await tester.tap(find.text('Merkitse liike valmiiksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Merkitse silti'));
    await tester.pumpAndSettle();
    expect(find.byType(SetLoggerScreen), findsNothing);
    expect(e.sets, hasLength(1));
  });

  testWidgets(
    'Tallennus alareunassa (uusi ilme 30.12.), Merkitse liike valmiiksi vasta tehtyjen sarjojen alla (käyttäjä 15.11.)',
    (tester) async {
      await tall(tester);
      await logger(
        tester,
        'Taukopenkki',
        sets: [SetEntry(20, 8, rir: 3), SetEntry(40, 6, rir: 3), SetEntry(60, 6, rir: 1)],
      );
      final card = find.byKey(const ValueKey('setCard'));
      expect(find.descendant(of: card, matching: find.text('Sarja 4')), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('saveBar')), matching: find.text('Muutama')),
        findsOneWidget,
        reason: 'tallennus alareunassa',
      );
      expect(find.descendant(of: card, matching: find.text('Merkitse liike valmiiksi')), findsNothing);
      expect(find.text('TEHDYT SARJAT · 3'), findsOneWidget);
      final done = tester.getRect(find.byKey(const ValueKey('markDone')));
      final lastSet = tester.getRect(find.text('Sarja 3'));
      final save = tester.getRect(find.byKey(const ValueKey('saveBar')));
      expect(done.top, greaterThan(lastSet.bottom), reason: 'viimeisen sarjan alla');
      expect(save.top - done.bottom, greaterThan(70), reason: 'kaukana tallennuspainikkeista');
    },
  );

  testWidgets('Viimeisen sarjan tuplanapautus ei merkitse liikettä valmiiksi eikä tallenna kahdesti', (tester) async {
    await tall(tester);
    final e = ExerciseEntry('Penkkipunnerrus', [SetEntry(60, 8), SetEntry(60, 8)]);
    await tester.pumpWidget(
      MaterialApp(
        home: SetLoggerScreen(
          date: DateTime(2026, 11, 12),
          entry: e,
          onChanged: () async {},
          target: Target(3, 6, 10, '1–2', 120, ''),
        ),
      ),
    );
    await tester.pump();
    final at = tester.getCenter(find.text('Muutama'));
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 60));
    expect(e.sets, hasLength(3));
    expect(find.byKey(const ValueKey('exerciseDone')), findsOneWidget);
    // Toinen napautus osuu samaan kohtaan, johon "Liike valmis" juuri tuli.
    await tester.tapAt(at);
    await tester.tap(find.byKey(const ValueKey('exerciseDone')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SetLoggerScreen), findsOneWidget, reason: 'näkymä ei sulkeudu');
    expect(find.byType(AlertDialog), findsNothing);
    expect(e.sets, hasLength(3));
    rest.stop();
  });

  testWidgets('Suuri teksti: paino- ja toistoruutu samankorkuiset, luvut samalla tasolla (käyttäjä 15.11.)', (
    tester,
  ) async {
    await tall(tester, width: 1080);
    final e = ExerciseEntry('Käsipainopystypunnerrus', [SetEntry(20, 8)]);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 2333), textScaler: TextScaler.linear(1.6)),
          child: SetLoggerScreen(date: DateTime(2026, 11, 12), entry: e, onChanged: () async {}),
        ),
      ),
    );
    await tester.pump();
    final card = find.byKey(const ValueKey('setCard'));
    final kg = tester.getRect(find.descendant(of: card, matching: find.textContaining('20')).first);
    final reps = tester.getRect(find.descendant(of: card, matching: find.textContaining('8')).first);
    expect((kg.center.dy - reps.center.dy).abs(), lessThan(2));
    final minus = find.descendant(of: card, matching: find.byIcon(Icons.remove));
    expect((tester.getRect(minus.at(0)).top - tester.getRect(minus.at(1)).top).abs(), lessThan(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Edellinen paras sarja yksikön kanssa: "62,5 kg × 6", aika "60 s" (käyttäjä 25.11.)', (tester) async {
    await tall(tester);
    store.workouts = [
      Workout(
        date: DateTime(2026, 11, 9),
        exercises: [
          ExerciseEntry('Penkkipunnerrus', [SetEntry(60, 8), SetEntry(62.5, 6)]),
          ExerciseEntry('Lankku', [SetEntry(0, 60), SetEntry(0, 45)]),
        ],
      ),
    ];
    addTearDown(() => store.workouts = []);
    await logger(tester, 'Penkkipunnerrus');
    String last() =>
        tester.widget<Text>(find.byKey(const ValueKey('lastRow'))).textSpan!.toPlainText().replaceAll('\u00A0', ' ');
    expect(last(), '62,5 kg × 6'); // vain paras sarja (käyttäjä 25.11.)
    await tester.pumpWidget(const SizedBox()); // uusi näkymä, ei edellisen tilaa
    await logger(tester, 'Lankku');
    expect(last(), '60 s');
    expect(find.textContaining('0×60', findRichText: true), findsNothing);
  });

  testWidgets('Levylaskuri: levyt näkyvät ja omien levyjen muutos päivittää', (tester) async {
    await tall(tester);
    store.workouts = [
      Workout(
        date: DateTime(2026, 11, 9),
        exercises: [
          ExerciseEntry('Takakyykky', [SetEntry(102.5, 5)]),
        ],
      ),
    ];
    await logger(tester, 'Takakyykky', sets: [SetEntry(102.5, 5)]);
    expect(find.text('Levyt / puoli: 25 + 15 + 1,25'), findsOneWidget);
    await tester.tap(find.text('Levyt / puoli: 25 + 15 + 1,25'));
    await tester.pumpAndSettle();
    expect(find.text('Levylaskuri'), findsOneWidget);
    // 15 pois käytöstä: 20 + 20 + 1,25 (vähiten levyjä).
    await tester.tap(find.byKey(const ValueKey('plate_15')));
    await tester.pumpAndSettle();
    expect(settings.plates.contains(15), isFalse);
    expect(find.text('Levyt / puoli: 20 + 20 + 1,25'), findsWidgets, reason: 'vähiten levyjä');
    // Ei tarkalleen: 1,25 pois → lähin paino ja Käytä-painike.
    await tester.tap(find.byKey(const ValueKey('plate_1,25')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Lähin: 100 kg'), findsOneWidget);
    await tester.tap(find.text('Käytä 100 kg'));
    await tester.pumpAndSettle();
    expect(find.text('Levyt / puoli: 20 + 20'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Levylaskurin kuvat: viimeinen levy pysyy, tangon voi valita, ruudunlukija kuulee valinnan', (
    tester,
  ) async {
    await tall(tester);
    final plates = settings.plates, bar = settings.barKg;
    addTearDown(() => settings.setPlates(plates, bar));
    final semantics = tester.ensureSemantics();
    settings.setPlates([20], 20);
    await logger(tester, 'Takakyykky', sets: [SetEntry(60, 5)]);
    await tester.tap(find.text('Levyt / puoli: 20'));
    await tester.pumpAndSettle();
    final plate = find.byKey(const ValueKey('plate_20'));
    expect(tester.getSemantics(plate), isSemantics(label: '20', isButton: true, isSelected: true, hasTapAction: true));
    await tester.tap(plate);
    await tester.pumpAndSettle();
    expect(settings.plates, [20], reason: 'ainakin yksi levy jää');
    await tester.tap(find.byKey(const ValueKey('bar_15')));
    await tester.pumpAndSettle();
    expect(settings.barKg, 15);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('Sarjan korjaus: levyt liikkeen omalla tangolla, ja tangon vaihto näkyy heti (yötesti 2.1.2027)', (
    tester,
  ) async {
    await tall(tester);
    addTearDown(() => settings.setExerciseBar('Takakyykky', null));
    settings.setExerciseBar('Takakyykky', 10);
    await logger(tester, 'Takakyykky', sets: [SetEntry(60, 5)]);
    expect(find.text('Levyt / puoli: 25'), findsOneWidget);
    await tester.tap(find.text('Sarja 1'));
    await tester.pumpAndSettle();
    expect(find.text('Levyt / puoli: 25'), findsNWidgets(2), reason: 'kirjaus ja korjaus samalla tangolla');
    await tester.tap(find.byType(PlateLine).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('exerciseBar_20')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Valmis').last);
    await tester.pumpAndSettle();
    expect(find.text('Levyt / puoli: 20'), findsNWidgets(2));
  });

  testWidgets('Levyrivi ja laskuri: tankoa kevyempi, liian pieni lisä ja mahdoton paino tiedostosta', (tester) async {
    await tall(tester);
    Future<void> at(double kg) async {
      await tester.pumpWidget(const SizedBox());
      await logger(tester, 'Takakyykky', sets: [SetEntry(kg, 5)]);
    }

    await at(10);
    await tester.tap(find.byType(PlateLine));
    await tester.pumpAndSettle();
    expect(find.text('Kevyempi kuin tanko (20 kg)'), findsNWidgets(2), reason: 'rivi ja laskuri sanovat saman');
    await at(21);
    expect(find.text('Levyt / puoli: 0 · ei tarkalleen'), findsOneWidget);
    await at(99999999);
    expect(find.textContaining('Levyt / puoli'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Levyrivi vain tankoliikkeissä', (tester) async {
    await tall(tester);
    await logger(tester, 'Hauiskääntö', sets: [SetEntry(12, 10)]);
    expect(find.byType(PlateLine), findsNothing);
  });

  testWidgets('Prosenttilaskuri: rivin napautus asettaa painon', (tester) async {
    await tall(tester);
    store.workouts = [
      Workout(
        date: DateTime(2026, 11, 9),
        exercises: [
          ExerciseEntry('Penkkipunnerrus', [SetEntry(90, 4, rir: 0)]),
        ],
      ),
    ];
    await logger(tester, 'Penkkipunnerrus', sets: [SetEntry(60, 8)]);
    await tester.tap(find.byTooltip('Prosenttia maksimista'));
    await tester.pumpAndSettle();
    // e1RM 90 × (1 + 4/30) = 102 → pyöristettynä 102,5; 80 % = 82 → 82,5.
    expect(find.textContaining('Arvio kirjatuista sarjoista: 102 kg'), findsOneWidget);
    await tester.tap(find.text('80 %'));
    await tester.pumpAndSettle();
    expect(find.text('Levyt / puoli: 25 + 5 + 1,25'), findsOneWidget, reason: '82,5 kg valittu');
  });

  testWidgets('Pudotussarja painoporrasta kevyemmällä painolla tallentuu kerran eikä kaadu', (tester) async {
    // Testikierros 15.11.: 1 kg + Pudotus heitti virheen (clamp(0, negatiivinen)); tallennus näytti kuolleelta
    // ja jokainen napautus lisäsi piilossa uuden sarjan.
    SetLoggerScreen.repeatGuard = Duration.zero;
    addTearDown(() => SetLoggerScreen.repeatGuard = const Duration(milliseconds: 600));
    await tall(tester);
    final e = await logger(tester, 'Penkkipunnerrus', sets: [SetEntry(1, 5, rir: 1)]);
    await tester.tap(find.text('Pudotus'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Ei yhtään'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(e.sets.length, 2);
    expect(e.sets.last.kind, dropSet);
  });

  testWidgets('Pudotus ei korvaa itse muutettua painoa (yötesti 16.11.)', (tester) async {
    // OnePlus: paino 1 kg ja sitten Pudotus → 15 kg (−20 % edellisestä). Itse syötetty paino säilyy.
    SetLoggerScreen.repeatGuard = Duration.zero;
    addTearDown(() => SetLoggerScreen.repeatGuard = const Duration(milliseconds: 600));
    await tall(tester);
    final e = await logger(tester, 'Penkkipunnerrus', sets: [SetEntry(100, 5, rir: 1)]);
    await tester.tap(find.byIcon(Icons.remove).first);
    await tester.pump();
    await tester.tap(find.text('Pudotus'));
    await tester.pump();
    await tester.tap(find.text('Ei yhtään'));
    await tester.pump();
    expect(e.sets.last.kind, dropSet);
    expect(e.sets.last.kg, 97.5, reason: 'itse vähennetty 100 → 97,5, ei 80');
    // Tallennuksen jälkeen pudotus jatkuu tavalliseen tapaan −20 %:lla.
    await tester.tap(find.text('Ei yhtään'));
    await tester.pump();
    expect(e.sets.last.kg, 77.5);
  });

  testWidgets('Pudotussarja: −20 % valmiiksi, AMRAP tallentuu ilman varaa ja palaa tavalliseen', (tester) async {
    // Sarjat peräkkäin heti: ohitetaan vahinkotoiston esto (oma testinsä alla).
    SetLoggerScreen.repeatGuard = Duration.zero;
    addTearDown(() => SetLoggerScreen.repeatGuard = const Duration(milliseconds: 600));
    await tall(tester);
    final e = await logger(tester, 'Penkkipunnerrus', sets: [SetEntry(100, 5, rir: 1)]);
    await tester.tap(find.text('Pudotus'));
    await tester.pump();
    expect(find.text('Levyt / puoli: 25 + 5'), findsOneWidget, reason: '80 kg');
    await tester.tap(find.text('Ei yhtään'));
    await tester.pump();
    expect(e.sets.last.kind, dropSet);
    expect(e.sets.last.kg, 80);
    await tester.tap(find.text('AMRAP'));
    await tester.pump();
    // Pudotuksista takaisin: työsarjan paino (100), ei pudotuksen jälkeistä 64 kg.
    expect(find.text('Levyt / puoli: 25 + 15'), findsOneWidget, reason: '100 kg');
    expect(find.text('Ei yhtään'), findsNothing);
    expect(find.text('Tallenna vastaamatta'), findsNothing, reason: 'AMRAP: vain yksi tallennuspainike');
    await tester.tap(find.text('Tallenna AMRAP-sarja'));
    await tester.pump();
    expect(e.sets.last.kind, amrapSet);
    expect(e.sets.last.rir, 0);
    expect(find.text('Ei yhtään'), findsOneWidget, reason: 'takaisin tavalliseen');
    expect(find.textContaining('AMRAP'), findsWidgets);
  });

  testWidgets('Ohita-palkin sulkeuduttua 1 s napautussuoja: sormen alle jäänyt painike ei tallenna (käyttäjä 15.11.)', (
    tester,
  ) async {
    SetLoggerScreen.repeatGuard = Duration.zero;
    addTearDown(() => SetLoggerScreen.repeatGuard = const Duration(milliseconds: 600));
    var now = DateTime(2026, 11, 15, 12);
    final old = RestTimer.clock;
    RestTimer.clock = () => now;
    addTearDown(() {
      RestTimer.clock = old;
      rest.stop();
      rest.closedAt = null;
    });
    await tall(tester);
    final e = await logger(tester, 'Penkkipunnerrus', sets: [SetEntry(100, 5, rir: 1)]);
    rest.start(90, 'Penkkipunnerrus');
    await tester.pump();
    await tester.tap(find.byTooltip('Ohita palautus'));
    await tester.pump();
    expect(rest.running, isFalse);
    await tester.tap(find.text('Muutama'));
    await tester.pump();
    expect(e.sets, hasLength(1), reason: 'napautus heti sulkeutumisen jälkeen ei tallenna');
    now = now.add(const Duration(milliseconds: 1100));
    await tester.tap(find.text('Muutama'));
    await tester.pump();
    expect(e.sets, hasLength(2), reason: '1 s jälkeen tavallinen tallennus');
    rest.stop();
  });

  testWidgets('Ohita-tuplanapautus ei avaa alla olevan sarjan korjausta (yötesti 16.11.)', (tester) async {
    var now = DateTime(2026, 11, 16, 12);
    final old = RestTimer.clock;
    RestTimer.clock = () => now;
    addTearDown(() {
      RestTimer.clock = old;
      rest.stop();
      rest.closedAt = null;
    });
    await tall(tester);
    await logger(tester, 'Penkkipunnerrus', sets: [SetEntry(100, 5, rir: 1)]);
    rest.start(90, 'Penkkipunnerrus');
    await tester.pump();
    await tester.tap(find.byTooltip('Ohita palautus'));
    await tester.pump();
    await tester.tap(find.textContaining('100 kg × 5').last);
    await tester.pumpAndSettle();
    expect(find.text('Korjaa sarja 1'), findsNothing, reason: 'napautus heti palkin sulkeuduttua');
    now = now.add(const Duration(milliseconds: 1100));
    await tester.tap(find.textContaining('100 kg × 5').last);
    await tester.pumpAndSettle();
    expect(find.text('Korjaa sarja 1'), findsOneWidget);
  });

  testWidgets('Vain kehonpainolla tehtävä liike alkaa lisäpainosta 0 (yötesti 16.11.)', (tester) async {
    await tall(tester);
    final e = await logger(tester, 'Leuanveto');
    await tester.tap(find.text('Muutama'));
    await tester.pump();
    expect(e.sets.single.kg, 0);
    await tester.pumpWidget(const SizedBox()); // uusi näkymä (ei samaa tilaa ja tuplanapautussuojaa)
    final p = await logger(tester, 'Penkkipunnerrus');
    await tester.tap(find.text('Muutama'));
    await tester.pump();
    expect(p.sets.single.kg, 20, reason: 'tankoliike ennallaan');
  });

  testWidgets('Tuplanapautus tallentaa sarjan kerran (vahinkotoisto)', (tester) async {
    // Suoja mittaa oikeaa aikaa: kuormitetulla koneella kolme napautusta veivät yli 600 ms (yötesti 16.12.).
    SetLoggerScreen.repeatGuard = const Duration(seconds: 30);
    addTearDown(() => SetLoggerScreen.repeatGuard = const Duration(milliseconds: 600));
    await tall(tester);
    final e = await logger(tester, 'Penkkipunnerrus', sets: [SetEntry(100, 5, rir: 1)]);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Muutama'));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(e.sets.length, 2, reason: 'kolme nopeaa napautusta = yksi uusi sarja');
  });

  testWidgets('Supersarjan luonti treenissä ⋮-valikosta', (tester) async {
    await tall(tester);
    final w = Workout(
      date: DateTime(2026, 11, 12),
      title: 'Veto',
      exercises: [
        ExerciseEntry('Leuanveto', [SetEntry(0, 8)]),
        ExerciseEntry('Pystypunnerrus', [SetEntry(40, 8)]),
      ],
    );
    await tester.pumpWidget(MaterialApp(home: WorkoutScreen(workout: w)));
    await tester.pump();
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supersarjat'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Pystypunnerrus')));
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Leuanveto')));
    await tester.pump();
    await tester.tap(find.text('Yhdistä (2)'));
    await tester.pumpAndSettle();
    expect(w.supersets, [
      ['Pystypunnerrus', 'Leuanveto'],
    ]);
    expect(find.text('Supersarja A'), findsOneWidget);
    expect(find.text('A1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final lang in ['en', 'se']) {
    testWidgets('Uudet näkymät kielellä $lang kapealla näytöllä ilman ylivuotoa', (tester) async {
      await tall(tester, width: 900); // 300 dp
      final en = parsePo(File('assets/l10n/en.po').readAsStringSync());
      debugSetCatalog(lang, lang == 'en' ? en : parsePo(File('assets/l10n/$lang.po').readAsStringSync()), english: en);
      addTearDown(() => debugSetCatalog('fi', const {}));
      store.workouts = [
        Workout(
          date: DateTime(2026, 11, 9),
          exercises: [
            ExerciseEntry('Takakyykky', [SetEntry(100, 5, rir: 1)]),
          ],
        ),
      ];
      await logger(tester, 'Takakyykky', sets: [SetEntry(101, 5, kind: dropSet)]);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Levyt'), findsNothing, reason: 'ei suomea');
      await tester.tap(find.byType(PlateLine));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'levylaskuri');
      expect(find.textContaining('Omat levyt'), findsNothing);
      Navigator.of(tester.element(find.byType(SetLoggerScreen))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.percent));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'prosentit');
      expect(find.textContaining('Arvio kirjatuista'), findsNothing);
    });
  }

  test('Kahvakuulaohjelmat: vain kuula- tai kehonpainoliikkeitä, ehdotukset kuulakokoina', () {
    for (final kb in kbFocuses.keys) {
      for (final days in [2, 3, 4]) {
        final p = generateProgram(
          goal: 'kunto',
          experience: 'keski',
          days: days,
          minutes: 60,
          injuries: const [],
          equipment: {'kahvakuula'},
          kbFocus: kb,
        );
        expect(p.kbFocus, kb);
        expect(parseProgram(programToMarkdown(p))!.plan.length, p.plan.length, reason: '$kb tallentuu');
        for (final it in p.plan.expand((d) => d.items)) {
          final eq = exerciseEquipment[it.exercise] ?? const {};
          expect(eq.contains(Equip.kahvakuula) || eq.contains(Equip.kehonpaino), isTrue, reason: '$kb: ${it.exercise}');
          expect(isBarbell(it.exercise), isFalse);
          final tg = targetFor(p, it, DateTime(2026, 11, 12));
          expect(tg.sets, greaterThan(0));
        }
        // Veto vähintään puolet työnnöstä (kahvakuulalla ei pystyvetoa).
      }
    }
    // Ehdotus: 15 toistoa, varaa muutama → seuraava kuulakoko.
    store.workouts = [
      Workout(
        date: DateTime(2026, 11, 9),
        exercises: [
          ExerciseEntry('Kahvakuulapystypunnerrus', [SetEntry(16, 15, rir: 1), SetEntry(16, 15, rir: 1)]),
        ],
      ),
    ];
    final s = suggestNext('Kahvakuulapystypunnerrus', DateTime(2026, 11, 12))!;
    expect(kettlebellSizes.contains(s.kg), isTrue);
    expect(s.kg, greaterThan(16));
  });
}
