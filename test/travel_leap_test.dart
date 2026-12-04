import 'dart:io';

import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/health.dart';
import 'package:treenipaivakirja/health_bulk.dart';
import 'package:treenipaivakirja/import_export.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/sleep.dart';
import 'package:treenipaivakirja/stats.dart';
import 'package:treenipaivakirja/ui/widgets.dart' show workoutClock;

// Matkustus ja karkauspäivä, myös varmuuskopion palautus toisella vyöhykkeellä (käyttäjä 3.12.). Hetket UTC:nä, joten
// testi on sama joka vyöhykkeellä: aja myös TZ=America/Los_Angeles, Asia/Kolkata … (tools/test_at.sh).

/// Alku ja 40 min myöhempi loppu kellonaikoina.
(TimeOfDay, TimeOfDay) _clocks(int h, int m, int eh, int em) =>
    (TimeOfDay(hour: h, minute: m), TimeOfDay(hour: eh, minute: em));

/// Juoksu Suomessa 3.12.2026 klo 00.30–01.00 (= 2.12. 22.30–23.00 UTC). Keksitty.
const _run =
    '---\ndate: 2026-12-03\ntitle: Juoksu\nactivity: Juoksu\ndistance: 5 km\nstart: 00:30\nzone: +02:00\n'
    'duration: 30 min\ntags: [treeni]\n---\n\n# Juoksu 2026-12-03\n';

HealthCandidate _hc(DateTime utc, int min, {int type = 56, List<(DateTime, int)> hr = const []}) => HealthCandidate(
  session: true,
  start: utc.toLocal(),
  end: utc.add(Duration(minutes: min)).toLocal(),
  app: 'Kello',
  id: 'x${utc.millisecondsSinceEpoch}$type',
  type: type,
  hrAvg: 140,
  hrSamples: hr,
);

void main() {
  late Directory a, b;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    a = Directory.systemTemp.createTempSync('gievra-a');
    b = Directory.systemTemp.createTempSync('gievra-b');
  });
  tearDown(() {
    settings
      ..folder = null
      ..pauses = [];
    store.workouts = [];
    a.deleteSync(recursive: true);
    b.deleteSync(recursive: true);
  });

  group('aikavyöhyke', () {
    test('zone-rivi: edestakaisin, mahdoton arvo ohitetaan, vanha tiedosto ei muutu', () {
      for (final z in [0, 120, 330, 345, 840, -210, -480]) {
        expect(parseZone(zoneText(z)), z);
      }
      for (final s in [null, '', '+2', '+25:00', '+02:75', 'EET', '02:00']) {
        expect(parseZone(s), isNull, reason: '$s');
      }
      expect(workoutToMarkdown(parseWorkout(_run)), contains('start: 00:30\nzone: +02:00\n'));
      final old = workoutToMarkdown(parseWorkout(_run.replaceFirst('zone: +02:00\n', '')));
      expect(old, isNot(contains('zone:')));
      // Uusi treeni saa puhelimen vyöhykkeen; kopio säilyttää sen.
      final now = DateTime.now();
      final w = Workout(date: now, activity: 'Juoksu')..setStart(now);
      expect(w.copy().zone, now.timeZoneOffset.inMinutes);
      expect(w.copy().startedAt!.difference(now).inMinutes, 0);
    });

    test('kellonaika ja päivä pysyvät, oikea hetki tiedetään', () {
      final w = parseWorkout(_run);
      expect((w.date.day, w.started!.hour, w.started!.minute), (3, 0, 30));
      expect(w.startedAt!.toUtc(), DateTime.utc(2026, 12, 2, 22, 30));
      expect(workoutWindow(w).$1.toUtc(), DateTime.utc(2026, 12, 2, 22, 30));
      final t = w.wallTime(DateTime.utc(2026, 12, 2, 22, 45));
      expect((t.day, t.hour, t.minute), (3, 0, 45));
    });

    test(
      'varmuuskopio toisella vyöhykkeellä: päivä ja aika ennallaan, kellon sama harjoitus ei tule kahdesti',
      () async {
        settings.folder = a.path;
        await files.write('2026/2026-12-03.md', _run);
        await store.reload();
        final zip = await exportZip();
        settings.folder = b.path;
        store.workouts = [];
        await applyImport(readZip(zip));
        await store.reload();
        expect(File(p.join(b.path, '2026/2026-12-03.md')).readAsStringSync(), _run, reason: 'tavu tavulta');
        final w = store.workouts.single;
        expect((w.date.day, w.started!.hour), (3, 0));
        final same = _hc(DateTime.utc(2026, 12, 2, 22, 31), 29);
        final (fresh, done) = newHealthSessions([same], store.workouts);
        expect((fresh.length, done), (0, 1));
        expect(bulkPlan([same], store.workouts).single.kind, isNot(BulkKind.add));
        expect(bulkWorkouts([same], store.workouts).$1, isEmpty);
        expect(rankCandidates(w, [same]), [same]);
        // Samaan kellonaikaan muualla on eri harjoitus.
        final other = _hc(DateTime.utc(2026, 12, 3, 8, 30), 30);
        expect(newHealthSessions([other], store.workouts).$1, [other]);
        expect(rankCandidates(w, [other]), isEmpty);
      },
    );

    test('salitreeni, joka on puhelimen vyöhykkeellä eri päivää, on silti sama', () {
      final gym = parseWorkout(
        '---\ndate: 2026-12-03\ntitle: A\nstart: 00:30\nzone: +02:00\nduration: 60 min\n---\n\n## Takakyykky\n1. 100 kg × 5\n',
      );
      final c = _hc(DateTime.utc(2026, 12, 2, 22, 30), 60, type: 70);
      expect(sameWorkout(c, gym), isTrue);
    });

    test('kellonaika, jota puhelimen vyöhykkeellä ei ole (kesäaikaan siirtyminen), säilyy tiedostossa ja hetkessä', () {
      // Keksittyjä. Berliini 28.3.2027 klo 3.30 (+02:00): Helsingissä 3.00–4.00 puuttuu sinä yönä. Helsinki 14.3.2027
      // klo 2.30: New Yorkissa 2.00–3.00 puuttuu. Kumpikin osuu aukkoon vain yhdellä vyöhykkeellä (TZ=America/New_York).
      for (final (day, clock, utc, clocks) in [
        ('2027-03-28', '03:30', DateTime.utc(2027, 3, 28, 1, 30), _clocks(3, 30, 4, 10)),
        ('2027-03-14', '02:30', DateTime.utc(2027, 3, 14, 0, 30), _clocks(2, 30, 3, 10)),
      ]) {
        final f =
            '---\ndate: $day\ntitle: Kävely\nactivity: Kävely\nstart: $clock\nzone: +02:00\n'
            'duration: 30 min\ntags: [treeni]\n---\n\n# Kävely $day\n';
        final w = parseWorkout(f);
        expect(w.startedAt!.toUtc(), utc, reason: day);
        expect(workoutToMarkdown(w), contains('start: $clock\nzone: +02:00\n'), reason: day);
        expect(workoutToMarkdown(w.copy()), contains('start: $clock\n'), reason: day);
        // Näkymät: alku ja siitä laskettu loppu tiedoston kellonaikana (yötesti 4.12.: näkyi tunnin pielessä).
        expect(workoutClock(w, w.started!), clocks.$1, reason: day);
        expect(workoutClock(w, w.started!.add(const Duration(minutes: 40))), clocks.$2, reason: day);
      }
    });

    test('kellon sykekäyrä alkaa treenin omana kellonaikana', () {
      final w = parseWorkout(_run);
      final t = DateTime.utc(2026, 12, 2, 22, 30);
      applyCandidate(
        w,
        _hc(t, 30, hr: [for (var i = 0; i < 60; i++) (t.add(Duration(seconds: 30 * i)).toLocal(), 120 + i)]),
      );
      expect(w.hrSeries!.encode(), contains(' 00:30:00 '));
    });
  });

  group('karkauspäivä', () {
    test('29.2. tallentuu, palautuu varmuuskopiosta ja kuuluu helmikuuhun; 29.2.2027 hylätään', () async {
      settings.folder = a.path;
      final d = DateTime(2028, 2, 29);
      final w = Workout(date: d, title: 'Kyykky')
        ..setStart(DateTime(2028, 2, 29, 23, 50))
        ..minutes = 40
        ..exercises.add(ExerciseEntry('Takakyykky', [SetEntry(100, 5)]));
      await store.save(w);
      settings.startPause('loma', DateTime(2028, 2, 27), DateTime(2028, 3, 1));
      await files.write(settingsFileName, settings.settingsToMarkdown());
      final zip = await exportZip();
      settings
        ..folder = b.path
        ..pauses = [];
      store.workouts = [];
      await applyImport(readZip(zip));
      await store.reload();
      final r = store.workouts.single;
      expect((r.date, r.started!.hour, r.zone), (d, 23, w.zone));
      expect(isoDate(r.date), '2028-02-29');
      expect(settings.pauses.single.covers(d), isTrue);
      expect((settings.pauses.single.start, settings.pauses.single.end), (DateTime(2028, 2, 27), DateTime(2028, 3, 1)));
      expect(() => parseWorkout('---\ndate: 2027-02-29\n---\n# x\n'), throwsFormatException);
    });

    test('päivälaskut karkausvuoden yli', () {
      expect(addDays(DateTime(2028, 2, 28), 1), DateTime(2028, 2, 29));
      expect(addDays(DateTime(2028, 2, 29), 1), DateTime(2028, 3, 1));
      expect(addDays(DateTime(2028, 2, 29), 366), DateTime(2029, 3, 1));
      expect(daysBetween(DateTime(2028, 2, 28), DateTime(2028, 3, 1)), 2);
      expect(daysBetween(DateTime(2027, 2, 28), DateTime(2027, 3, 1)), 1);
      expect(isoWeek(DateTime(2028, 2, 29)), 9);
      expect(isoWeek(DateTime(2028, 12, 31)), 52);
      expect(nextMonth(DateTime(2028, 2)), DateTime(2028, 3));
      expect(sameClock(DateTime(2028, 2, 28, 23, 30), 1), DateTime(2028, 2, 29, 23, 30));
      expect(parseSleep('- 2028-02-29: 23:00–07:00, 8 h 00 min\n- 2027-02-29: 23:00–07:00, 8 h 00 min\n').keys, [
        DateTime(2028, 2, 29),
      ]);
    });
  });
}
