import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/ui/locate.dart';

// Yötestin 27.12.2026 korjaukset: viimeisin sijainti pois varmuuskopiosta ja tuotujen treenien "kesken".
void main() {
  group('viimeisin sijainti', () {
    late Directory dir;
    File file() => File('${dir.path}/laite/sijainti.txt');
    setUp(() => lastLocationDir = dir = Directory.systemTemp.createTempSync('sijainti'));
    tearDown(() {
      lastLocationDir = null;
      dir.deleteSync(recursive: true);
    });

    test('vanha sijainti siirtyy asetuksista tiedostoon', () async {
      SharedPreferences.setMockInitialValues({'map_last_lat': 60.1, 'map_last_lon': 25.1, 'muu': 1});
      expect(await lastLocation(), (60.1, 25.1));
      final sp = await SharedPreferences.getInstance();
      expect(sp.getKeys(), {'muu'});
      expect(file().existsSync(), isTrue);
      expect(await lastLocation(), (60.1, 25.1));
    });

    test('uusi sijainti vain tiedostoon ja voittaa palautetun vanhan', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await lastLocation(), isNull);
      await saveLastLocation(61.5, 23.75);
      // Vanhasta varmuuskopiosta palautuneet asetukset eivät korvaa uutta.
      SharedPreferences.setMockInitialValues({'map_last_lat': 60.1, 'map_last_lon': 25.1});
      expect(await lastLocation(), (61.5, 23.75));
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    });

    test('rikkinäinen tiedosto: ei sijaintia, ei kaatumista', () async {
      SharedPreferences.setMockInitialValues({});
      file()
        ..parent.createSync()
        ..writeAsStringSync('höpö');
      expect(await lastLocation(), isNull);
    });

    test('kansio on rajattu pois varmuuskopiosta ja laitesiirrosta', () {
      const x = '<exclude domain="file" path="laite/" />';
      final rules = File('android/app/src/main/res/xml/data_extraction_rules.xml').readAsStringSync();
      expect(x.allMatches(rules).length, 2);
      expect(File('android/app/src/main/res/xml/backup_rules.xml').readAsStringSync(), contains(x));
    });
  });

  test('tuotu vanha treeni ei ole kesken, oma keskeneräinen on', () {
    final now = DateTime(2026, 12, 27, 12);
    Workout old() => Workout(date: DateTime(2024, 5, 1));
    expect(old().importedDone(now: now), isTrue);
    expect((old()..setStart(DateTime(2024, 5, 1, 18))).importedDone(now: now), isFalse);
    expect((old()..programDay = 'Koko keho A').importedDone(now: now), isFalse);
    expect(Workout(date: DateTime(2024, 5, 1), title: 'Selkä').importedDone(now: now), isFalse);
    expect(
      Workout(date: now).importedDone(now: now),
      isFalse,
      reason: 'tänään',
    );
  });
}
