import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:treenipaivakirja/drafts.dart';
import 'package:treenipaivakirja/models.dart';

void main() {
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('gievra-luonnos');
    ActivityDraft.dirOverride = tmp;
  });
  tearDown(() {
    ActivityDraft.dirOverride = null;
    tmp.deleteSync(recursive: true);
  });

  test('Keskeneräinen kirjaus palautuu: arvot, muistiinpanot ja näkymän oma tila', () async {
    final w = Workout(date: DateTime(2026, 11, 8), activity: 'Juoksu', title: 'Juoksu', session: 2)
      ..seconds = 1830
      ..minutes = 31
      ..distanceKm = 5.2
      ..intensity = 'kova'
      ..notes = 'tuulinen ilta';
    await ActivityDraft.save(w, extra: {'stopwatchMs': 61000});
    final d = await ActivityDraft.load();
    expect(d, isNotNull);
    final (back, extra) = d!;
    expect(
      (back.activity, back.session, back.seconds, back.distanceKm, back.intensity),
      ('Juoksu', 2, 1830, 5.2, 'kova'),
    );
    expect(back.notes.trim(), 'tuulinen ilta');
    expect(extra['stopwatchMs'], 61000);
    await ActivityDraft.clear();
    expect(await ActivityDraft.load(), isNull);
  });

  test('Yli vuorokauden vanha luonnos ei palaudu', () async {
    final w = Workout(date: DateTime(2026, 11, 8), activity: 'Kävely', title: 'Kävely');
    await ActivityDraft.save(w);
    final f = File('${tmp.path}/liikunta-luonnos.json');
    final m = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    m['saved'] = DateTime.now().subtract(const Duration(hours: 25)).toIso8601String();
    f.writeAsStringSync(jsonEncode(m));
    expect(await ActivityDraft.load(), isNull);
    expect(f.existsSync(), isFalse);
  });

  test('Rikkinäinen luonnostiedosto ei kaada sovellusta', () async {
    File('${tmp.path}/liikunta-luonnos.json').writeAsStringSync('{ei jsonia');
    expect(await ActivityDraft.load(), isNull);
  });

  test('Kesken jäänyt kirjoitus: edellinen luonnos palautuu, ja poisto siivoaa jäänteet', () async {
    await ActivityDraft.clear();
    await ActivityDraft.save(Workout(date: DateTime(2026, 11, 8), activity: 'Juoksu', title: 'Juoksu')..seconds = 600);
    for (var i = 0; i < 4; i++) {
      File('${tmp.path}/liikunta-luonnos.json.tmp$i').writeAsStringSync('{"saved": "2026-');
    }
    expect((await ActivityDraft.load())!.$1.seconds, 600);
    await ActivityDraft.clear();
    expect(tmp.listSync(), isEmpty);
  });

  test('Päällekkäiset tallennukset ja poisto: uusin jää, poistettu ei palaa', () async {
    Workout run(int s) => Workout(date: DateTime(2026, 11, 8), activity: 'Juoksu', title: 'Juoksu')..seconds = s;
    for (var round = 0; round < 20; round++) {
      await Future.wait([for (var i = 1; i <= 6; i++) ActivityDraft.save(run(round * 10 + i))]);
      expect((await ActivityDraft.load())!.$1.seconds, round * 10 + 6);
      final late = [for (var i = 1; i <= 3; i++) ActivityDraft.save(run(5000 + round * 10 + i))];
      await ActivityDraft.clear();
      await Future.wait(late);
      expect(tmp.listSync(), isEmpty, reason: 'kierros $round');
    }
  });
}
