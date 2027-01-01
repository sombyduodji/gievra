import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/hr_calc.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/ui/activity.dart';
import 'package:treenipaivakirja/ui/workout.dart' show SavedScreen;

// Sykevyön tietojen palautus tallennetun salitreenin sivulla (yötesti 28.12.): tallennus vaihtaa varaston treenin
// kopioon, joten sivun vanhaan olioon tehty palautus tai Kumoa ei tallentunut, vaikka ilmoitus kertoi palautuksesta.
void main() {
  late Directory dir;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('gievra-vyo');
    settings
      ..folder = dir.path
      ..watch = true;
    store.workouts = [];
  });
  tearDown(() {
    settings
      ..folder = null
      ..watch = false;
    store.workouts = [];
    dir.deleteSync(recursive: true);
  });

  final day = DateTime(2026, 11, 20);
  Workout gym() => Workout(date: day, title: 'Treeni')
    ..seconds = 1800
    ..feeling = 3
    ..hrAvg = 118
    ..hrMax = 151
    ..hrSource = 'sykevyö'
    ..kcal = 300
    ..kcalSource = 'syke'
    ..hrSeries = HrSeries(DateTime(2026, 11, 20, 17, 30), 5, [110, 118, 126])
    ..exercises.add(ExerciseEntry('Etukyykky', [SetEntry(60, 5)]));

  Workout? stored() => store.workouts.where((x) => x.date == day).firstOrNull;

  Future<void> settle(WidgetTester tester) async {
    for (var k = 0; k < 15; k++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Tallennus kirjoittaa oikean tiedoston: odotetaan tulosta enintään ~10 s (kuormitettu kone, yötesti 28.12.).
  Future<void> until(WidgetTester tester, bool Function() ok) async {
    for (var k = 0; k < 500 && !ok(); k++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 10));
    }
    await settle(tester);
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => store.save(gym()));
    await tester.pumpWidget(MaterialApp(home: SavedScreen(workout: gym())));
    await settle(tester);
  }

  /// Kellon tiedot -paneelista keskisykkeet [values] peräkkäin; testissä ei ole näppäimistöä, jonka avautuminen ja
  /// sulkeutuminen piirtäisi paneelin uudelleen.
  Future<void> edit(WidgetTester tester, List<String> values) async {
    await tester.tap(find.text('keskisyke').first);
    await settle(tester);
    for (final v in values) {
      await tester.tap(find.text('keskisyke').last);
      await tester.pumpAndSettle();
      await settle(tester); // edellinen tallennus voi valmistua vasta nyt, kun kysymys on jo auki
      await settle(tester);
      await tester.enterText(find.byType(TextField), v);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle(); // ei odoteta tiedoston kirjoitusta
    }
    await until(tester, () => stored()?.hrAvg == int.parse(values.last));
    await tester.tapAt(const Offset(200, 60)); // paneeli kiinni
    await settle(tester);
  }

  final row = find.byKey(const ValueKey('beltRestore'));

  testWidgets('Kaksi muutosta, palautus ja Kumoa tallentuvat', (tester) async {
    await open(tester);
    expect(row, findsNothing);
    await edit(tester, ['99', '88']);
    expect(stored()!.hrAvg, 88);
    await tester.ensureVisible(row);
    await tester.tap(row);
    await until(tester, () => stored()!.hrAvg == 118 && find.text('Kumoa').evaluate().isNotEmpty);
    expect((stored()!.hrAvg, stored()!.hrSource, stored()!.belt), (118, 'sykevyö', null));
    expect(row, findsNothing);
    await tester.tap(find.text('Kumoa'));
    await until(tester, () => stored()!.hrAvg == 88 && row.evaluate().isNotEmpty);
    expect((stored()!.hrAvg, stored()!.hrSource, stored()!.belt?.hrAvg), (88, 'käsin', 118));
    expect(row, findsOneWidget);
  });

  testWidgets('Kumoa ei tuo sillä välin poistettua treeniä takaisin', (tester) async {
    await open(tester);
    await edit(tester, ['88']);
    await tester.ensureVisible(row);
    await tester.tap(row);
    await until(tester, () => stored()!.hrAvg == 118 && find.text('Kumoa').evaluate().isNotEmpty);
    await tester.runAsync(() => store.delete(day));
    await tester.tap(find.text('Kumoa'));
    await settle(tester);
    expect(stored(), isNull);
  });

  Future<void> openRun(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    final run = gym()
      ..title = 'Juoksu'
      ..activity = 'Juoksu'
      ..exercises.clear()
      ..belt = const BeltData(hrAvg: 140, hrMax: 165)
      ..hrSource = 'käsin';
    await tester.runAsync(() => store.save(run));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () =>
                Navigator.of(c)
                    .push(MaterialPageRoute<void>(builder: (_) => ActivityScreen(workout: stored()!.copy()))),
            child: const Text('avaa'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('avaa'));
    await settle(tester);
    await tester.tap(find.text('Muokkaa').first);
    await settle(tester);
    await tester.tap(find.text('Muokkaa').last);
    await settle(tester);
  }

  /// Takaisin muokkauksesta: kysytään, ja [answer] on painike.
  Future<void> leave(WidgetTester tester, String answer) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Tallennetaanko muutokset?'), findsOneWidget);
    await tester.tap(find.text(answer).last);
    await settle(tester);
  }

  // Käyttäjä 1.1.2027: muokkauksessa palautus ja kellon tiedot odottavat Tallenna-painiketta. Ennen ne tallentuivat heti
  // ja veivät mukanaan muutkin keskeneräiset muutokset.
  for (final (answer, hr) in [('Hylkää', 118), ('Tallenna', 140)]) {
    testWidgets('Liikunnan sivu: palautus odottaa tallennusta ($answer)', (tester) async {
      await openRun(tester);
      await tester.tap(row);
      await settle(tester);
      expect(find.text('Kumoa'), findsOneWidget);
      expect(row, findsNothing, reason: 'palautettu näkyy muokkauksessa');
      expect((stored()!.hrAvg, stored()!.belt?.hrAvg), (118, 140), reason: 'tiedostossa vielä ennallaan');
      await leave(tester, answer);
      await until(tester, () => stored()!.hrAvg == hr);
      expect(stored()!.hrAvg, hr);
      expect(stored()!.hrSource, answer == 'Tallenna' ? 'sykevyö' : 'käsin');
      expect(stored()!.belt?.hrAvg, answer == 'Tallenna' ? null : 140);
      expect(find.text('avaa'), findsOneWidget);
      expect(find.text('Kumoa'), findsNothing, reason: 'suljettua ei enää kumota');
    });
  }

  testWidgets('Liikunnan sivu: palautus ja Kumoa: ei muutoksia, joten poistuttaessa ei kysytä', (tester) async {
    await openRun(tester);
    await tester.tap(row);
    await settle(tester);
    await tester.tap(find.text('Kumoa'));
    await settle(tester);
    expect(row, findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Tallennetaanko muutokset?'), findsNothing);
    expect(find.text('avaa'), findsOneWidget);
    expect((stored()!.hrAvg, stored()!.belt?.hrAvg), (118, 140));
  });

  for (final (answer, hr) in [('Hylkää', 118), ('Tallenna', 101)]) {
    testWidgets('Liikunnan sivu: käsin muutettu syke odottaa tallennusta ($answer)', (tester) async {
      await openRun(tester);
      await tester.tap(find.text('keskisyke').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '101');
      await tester.tap(find.text('OK'));
      await settle(tester);
      expect(stored()!.hrAvg, 118, reason: 'tiedostossa vielä ennallaan');
      await leave(tester, answer);
      await until(tester, () => stored()!.hrAvg == hr);
      expect(stored()!.hrAvg, hr);
    });
  }

  testWidgets('Liikunnan sivu: palautuksen hylkäys hylkää muutkin muutokset (muistiinpano)', (tester) async {
    await openRun(tester);
    await tester.enterText(find.byType(TextField).last, 'keskeneräinen');
    await tester.tap(row);
    await settle(tester);
    await leave(tester, 'Hylkää');
    expect(stored()!.notes, isNot(contains('keskeneräinen')));
    expect(stored()!.hrAvg, 118);
  });
}
