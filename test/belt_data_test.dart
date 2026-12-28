import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/belt_data.dart';
import 'package:treenipaivakirja/health.dart';
import 'package:treenipaivakirja/health_update.dart';
import 'package:treenipaivakirja/heart_rate.dart';
import 'package:treenipaivakirja/hr_calc.dart';
import 'package:treenipaivakirja/l10n.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/ui/bug_report.dart';
import 'package:treenipaivakirja/ui/watch.dart';

// Sykevyön alkuperäiset tiedot säilyvät muokattaessa ja ovat palautettavissa (käyttäjä 27.12.). Keksityt arvot.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    debugSetCatalog('fi', const {});
  });

  final start = DateTime(2026, 11, 13, 17);
  Workout run() => Workout(date: DateTime(2026, 11, 13), title: 'Juoksu', activity: 'Juoksu')
    ..seconds = 1800
    ..hrAvg = 140
    ..hrMax = 165
    ..hrSource = 'sykevyö'
    ..kcal = 410
    ..kcalSource = 'syke'
    ..hrSeries = HrSeries(start, 5, [138, 142, 140]);
  HealthCandidate cand({List<(DateTime, int)> samples = const []}) => HealthCandidate(
    session: true,
    id: 'x',
    start: start,
    end: start.add(const Duration(minutes: 30)),
    app: 'Testikello',
    hrAvg: 150,
    hrMax: 175,
    kcal: 520,
    hrSamples: samples,
  );
  Workout reload(Workout w) => parseWorkout(workoutToMarkdown(w));

  test('Muuttamaton treeni: ei kopiota eikä uusia rivejä', () {
    final w = run();
    expect(workoutToMarkdown(w), isNot(contains('belt_')));
    expect(canRestoreBelt(w), isFalse);
  });

  test('Kellon tiedot korvaavat vyön: kopio tiedostossa, palautus antaa täsmälleen alkuperäisen tiedoston', () {
    final original = workoutToMarkdown(run());
    for (final samples in [
      <(DateTime, int)>[],
      [for (var i = 0; i < 60; i++) (start.add(Duration(seconds: i * 30)), 150)],
    ]) {
      for (final viaUpdate in [false, true]) {
        var w = run();
        if (viaUpdate) {
          applyHcChanges(w, cand(samples: samples), {HcField.hr, HcField.kcal});
        } else {
          applyCandidate(w, cand(samples: samples), replace: true);
        }
        w = reload(reload(w));
        expect((w.hrAvg, w.kcal, w.hrSource), (150, 520, 'kello'));
        expect(workoutToMarkdown(w), contains('belt_series: 5 17:00:00 138 142 140'));
        expect(canRestoreBelt(w), isTrue);
        restoreBelt(w);
        expect(workoutToMarkdown(w), original);
        expect(canRestoreBelt(w), isFalse);
      }
    }
  });

  test('Pidä nykyiset: vyön tiedot eivät muutu, ei kopiota', () {
    final w = run();
    applyCandidate(w, cand());
    expect(w.belt, isNull);
  });

  test('Käsin muutettu: käyrä vain kerran tiedostossa, toinen muutos ei koske kopioon', () {
    var w = run();
    keepBelt(w);
    w
      ..hrAvg = 120
      ..hrSource = 'käsin';
    w = reload(w);
    final md = workoutToMarkdown(w);
    expect(md, contains('belt_hr_avg: 140'));
    expect(md, isNot(contains('belt_series')), reason: 'sama käyrä kuin nykyinen');
    keepBelt(w);
    applyCandidate(w, cand(), replace: true);
    w = reload(w);
    expect((w.belt!.hrAvg, w.belt!.kcal), (140, 410));
    expect(w.belt!.series!.values, [138, 142, 140]);
    restoreBelt(w);
    expect(workoutToMarkdown(w), workoutToMarkdown(run()));
  });

  test('Kellon tai käsin kirjattu syke ilman vyötä: ei kopiota', () {
    for (final src in ['kello', 'käsin', null]) {
      final w = run()..hrSource = src;
      keepBelt(w);
      expect(w.belt, isNull, reason: '$src');
    }
  });

  test('Käyrätön vyötieto: kellon käyrä ei päädy vyön käyräksi', () {
    var w = run()..hrSeries = null;
    applyCandidate(w, cand(samples: [(start, 150), (start.add(const Duration(minutes: 5)), 152)]), replace: true);
    expect(w.hrSeries, isNotNull);
    w = reload(w);
    expect(w.belt!.series, isNull);
    restoreBelt(w);
    expect(w.hrSeries, isNull);
  });

  test('Käsin kirjatut kalorit ennen vyön muutosta eivät ole vyön; Gievran uudelleenlasku ei ole vaihto', () {
    final w = run()
      ..kcal = 500
      ..kcalSource = 'käsin';
    keepBelt(w);
    w.hrAvg = 100;
    restoreBelt(w);
    expect((w.hrAvg, w.kcal, w.kcalSource), (140, 500, 'käsin'));
    final v = run();
    keepBelt(v);
    v
      ..kcal = 300
      ..kcalSource = 'nopeus';
    expect(canRestoreBelt(v), isFalse);
  });

  test('Kumoa Health Connect -päivitys poistaa myös kopion', () {
    final w = run();
    final snap = HcSnapshot(w);
    applyHcChanges(w, cand(), {HcField.hr});
    expect(w.belt, isNotNull);
    snap.restore(w);
    expect(workoutToMarkdown(w), workoutToMarkdown(run()));
  });

  test('Käsin kirjattu ennen treenin loppua: vyön mittaus jää talteen; jatkettu treeni päivittää kopion', () {
    final w = Workout(date: DateTime(2026, 11, 13), title: 'Juoksu', activity: 'Juoksu')
      ..seconds = 1800
      ..hrAvg = 120
      ..hrSource = 'käsin';
    applyHeartRate(w, HrStats(140, 165, 3, HrSeries(start, 5, [138, 142, 140])));
    expect((w.hrAvg, w.belt!.hrAvg, w.belt!.hrMax), (120, 140, 165));
    applyHeartRate(w, HrStats(145, 170, 4, HrSeries(start, 5, [138, 142, 140, 170])));
    expect((w.hrAvg, w.belt!.hrAvg, w.belt!.hrMax), (120, 145, 170));
    restoreBelt(w);
    expect((w.hrAvg, w.hrMax, w.hrSource), (145, 170, 'sykevyö'));
  });

  test('Virheraportti: vyön tiedot ovat terveystietoja eivätkä mene mukaan oletuksena', () {
    final w = run();
    applyCandidate(w, cand(), replace: true);
    final (rest, health) = splitReportLines(workoutToMarkdown(w), reportHrKeys);
    expect(rest, isNot(contains('belt_')));
    expect(health, contains('belt_series'));
    expect(health, contains('belt_kcal_source'));
  });

  testWidgets('Rivi näkyy muutoksen jälkeen, palauttaa ja Kumoa tuo muutoksen takaisin', (tester) async {
    final w = run();
    var saves = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, set) => Scaffold(
            body: ListView(
              children: [
                WatchCard(w: w, onChanged: () => set(() {})),
                BeltRestoreRow(
                  w,
                  onChanged: () async {
                    saves++;
                    set(() {});
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final row = find.byKey(const ValueKey('beltRestore'));
    expect(row, findsNothing);
    for (final (label, v) in [('keskisyke', '99'), ('maksimisyke', '0'), ('kalorit', '111')]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), v);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }
    expect((w.hrAvg, w.hrMax, w.kcal), (99, null, 111));
    expect(find.textContaining('ka 140 · max 165'), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect((w.hrAvg, w.hrMax, w.kcal, w.hrSource, w.kcalSource), (140, 165, 410, 'sykevyö', 'syke'));
    expect(row, findsNothing);
    await tester.tap(find.text('Kumoa'));
    await tester.pumpAndSettle();
    expect((w.hrAvg, w.hrMax, w.kcal, w.hrSource), (99, null, 111, 'käsin'));
    expect(row, findsOneWidget);
    expect(saves, 2);
  });
}
