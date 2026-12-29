import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/belt_data.dart';
import 'package:treenipaivakirja/daily_steps.dart';
import 'package:treenipaivakirja/health.dart';
import 'package:treenipaivakirja/health_bulk.dart';
import 'package:treenipaivakirja/health_update.dart';
import 'package:treenipaivakirja/import_export.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/ui/watch.dart';

// Askelten lähde omana rivinään (yötesti 29.12., käyttäjä 29.12.): kellon tiedon korjaus käsin ei pudota Health
// Connectista tuodun kävelyn askeleita päivän luvusta. Keksityt arvot.
void main() {
  final today = dateOnly(DateTime.now());
  Workout walk({String? source = 'WalkingPad', int? steps = 6000}) =>
      Workout(date: today, title: 'Kävely', activity: 'Kävely')
        ..started = today
        ..seconds = 3600
        ..distanceKm = 4
        ..steps = steps
        ..hrAvg = 104
        ..hrSource = 'kello'
        ..hcId = 'testi-1'
        ..healthSource = source;
  HealthCandidate cand(String app, {int? steps}) => HealthCandidate(
    session: true,
    start: today,
    end: today.add(const Duration(hours: 1)),
    app: app,
    hrAvg: 111,
    hrMax: 130,
    kcal: 300,
    steps: steps,
  );

  group('Tiedosto', () {
    test('Rivi vain, kun lähde eroaa kellon tietojen lähteestä; luku edestakaisin', () {
      final w = walk();
      expect(workoutToMarkdown(w), isNot(contains('steps_source')));
      w.setHealthSource(null);
      final md = workoutToMarkdown(w);
      expect(md, contains('steps_source: Health Connect (WalkingPad)\n'));
      expect(md, isNot(contains('watch_source')));
      final back = parseWorkout(md);
      expect(
        (back.healthSource, back.stepsSource, back.stepsFrom, back.steps),
        (null, 'WalkingPad', 'WalkingPad', 6000),
      );
      expect(workoutToMarkdown(back), md);
    });

    test('Molemmat lähteet; sulut ja ääkköset sovelluksen nimessä', () {
      final w = walk(source: 'Mätto (Pro)')..setHealthSource('Oura');
      final back = w.copy();
      expect((back.healthSource, back.stepsFrom), ('Oura', 'Mätto (Pro)'));
      expect(workoutToMarkdown(back), workoutToMarkdown(w));
    });

    test('Roskarivi, tyhjä lähde ja askeleton treeni ohitetaan', () {
      final md = workoutToMarkdown(walk()..setHealthSource(null));
      const line = 'steps_source: Health Connect (WalkingPad)';
      for (final bad in [
        'steps_source:',
        'steps_source: x',
        'steps_source: Health Connect',
        'steps_source: Health Connect ()',
      ]) {
        expect(parseWorkout(md.replaceFirst(line, bad)).stepsSource, isNull, reason: bad);
      }
      expect(parseWorkout(md.replaceFirst('steps: 6000\n', '')).stepsSource, isNull);
    });
  });

  group('Lähteen vaihtuminen', () {
    test('Käsin: askelten lähde säilyy, tyhjennys poistaa sen, käsin kirjatut eivät saa lähdettä', () {
      final w = walk()..setHealthSource(null);
      expect(w.stepsFrom, 'WalkingPad');
      w.setHealthSource(null); // toinen korjaus
      expect(w.stepsFrom, 'WalkingPad');
      w
        ..steps = null
        ..setHealthSource(null);
      expect(w.stepsFrom, isNull);
      w
        ..steps = 5000
        ..setHealthSource(null, newSteps: true);
      expect(w.stepsFrom, isNull);
      expect((walk(source: '')..setHealthSource(null)).stepsFrom, isNull);
      final own = walk(source: 'Oura', steps: null)..steps = 5000;
      expect((own..setHealthSource(null, newSteps: true)).stepsFrom, isNull);
    });

    test('Haku toisesta sovelluksesta: vain syke tai myös askeleet', () {
      final w = walk();
      applyCandidate(w, cand('Oura'));
      expect((w.healthSource, w.stepsFrom, w.steps), ('Oura', 'WalkingPad', 6000));
      applyCandidate(w, cand('Oura', steps: 5800), steps: true);
      expect((w.healthSource, w.stepsSource, w.stepsFrom, w.steps), ('Oura', null, 'Oura', 5800));
      final sameApp = walk()..setHealthSource(null);
      applyCandidate(sameApp, cand('WalkingPad'));
      expect((sameApp.healthSource, sameApp.stepsSource), ('WalkingPad', null));
    });

    test('Päivitys ja Kumoa; sykevyön palautus', () {
      final w = walk()..setHealthSource(null);
      final snap = HcSnapshot(w);
      applyHcChanges(w, cand('Oura', steps: 7000), {HcField.hr});
      expect((w.healthSource, w.stepsFrom, w.steps), ('Oura', 'WalkingPad', 6000));
      applyHcChanges(w, cand('Oura', steps: 7000), {HcField.steps});
      expect((w.stepsSource, w.stepsFrom, w.steps), (null, 'Oura', 7000));
      snap.restore(w);
      expect((w.healthSource, w.stepsFrom, w.steps), (null, 'WalkingPad', 6000));

      final b = walk()
        ..hrSource = 'sykevyö'
        ..hrAvg = 120;
      keepBelt(b);
      b.hrAvg = 99;
      restoreBelt(b);
      expect((b.hrAvg, b.healthSource, b.stepsFrom), (120, null, 'WalkingPad'));
    });

    test('Kaikkien tuonti: puuttuvat askeleet saavat oman lähteensä', () {
      final w = walk(source: 'Oura', steps: null);
      expect(fillMissing(w, cand('WalkingPad', steps: 4000)), contains(BulkGain.steps));
      expect((w.healthSource, w.stepsFrom, w.steps), ('Oura', 'WalkingPad', 4000));
      final x = walk(source: null, steps: null);
      fillMissing(x, cand('WalkingPad', steps: 4000));
      expect((x.healthSource, x.stepsSource), ('WalkingPad', null));
    });
  });

  group('Päivän luku', () {
    late Directory dir;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      dir = Directory.systemTemp.createTempSync('gievra-lahde');
      settings
        ..folder = dir.path
        ..watch = true
        ..dailySteps = true;
      await store.reload();
      await dailySteps.load();
      dailySteps
        ..debugSource = ((a, b) async => {
          today: (1000, ['Puhelimen askelmittari']),
        })
        ..debugRange = ((s, e) async => 200);
    });
    tearDown(() {
      dailySteps
        ..unwatchWorkouts()
        ..debugSource = null
        ..debugRange = null
        ..days.clear()
        ..apps.clear()
        ..added.clear()
        ..skipped.clear()
        ..hcTotal.clear();
      settings
        ..folder = null
        ..watch = false
        ..dailySteps = false;
      store.workouts = [];
      dir.deleteSync(recursive: true);
    });

    testWidgets('Sykkeen korjaus kortista: askeleet pysyvät; korjatut askeleet lasketaan', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.7;
      addTearDown(tester.view.reset);
      final w = walk();
      await tester.runAsync(() async {
        await store.save(w);
        await dailySteps.refresh();
      });
      expect(dailySteps.today, 1000 + 6000 - 200);
      dailySteps.watchWorkouts();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, set) => WatchCard(w: w, onChanged: () => set(() {})),
            ),
          ),
        ),
      );
      Future<void> edit(String box, String value, int expected) async {
        await tester.tap(find.text(box));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), value);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await store.save(w);
          for (var i = 0; i < 200 && (dailySteps.loading || dailySteps.today != expected); i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
        });
      }

      await edit('keskisyke', '101', 6800);
      expect((w.hrAvg, w.hrSource, w.healthSource, w.stepsFrom), (101, 'käsin', null, 'WalkingPad'));
      expect(dailySteps.today, 6800);
      await tester.runAsync(dailySteps.refresh);
      expect(dailySteps.today, 6800, reason: 'myös uudella haulla');
      await edit('askeleet', '7000', 7800);
      expect(dailySteps.today, 1000 + 7000 - 200);
      // Sovelluksen uudelleenkäynnistys: tiedostosta sama tulos.
      await tester.runAsync(() async {
        await store.reload();
        await dailySteps.refresh();
      });
      expect((store.workouts.single.stepsFrom, dailySteps.today), ('WalkingPad', 7800));
      expect(tester.takeException(), isNull);
    });

    test('Varmuuskopio ja palautus: tiedosto tavulleen sama ja askeleet lasketaan', () async {
      await store.save(walk()..setHealthSource(null));
      final path = '${dir.path}/${workoutPath(today, 1)}';
      final before = File(path).readAsStringSync();
      expect(before, contains('steps_source: Health Connect (WalkingPad)'));
      final zip = await exportZip();
      await store.delete(today);
      expect(await applyImport(readZip(zip)), 1);
      expect(File(path).readAsStringSync(), before);
      await dailySteps.refresh();
      expect(dailySteps.today, 6800);
    });
  });
}
