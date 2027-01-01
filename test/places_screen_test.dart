import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/maps/lipas.dart';
import 'package:treenipaivakirja/maps/map_store.dart';
import 'package:treenipaivakirja/maps/pmtiles.dart';
import 'package:treenipaivakirja/ui/locate.dart' show lastLocationDir;
import 'package:treenipaivakirja/ui/places_screen.dart';

import 'lipas_test.dart' show encode, lipasOf;
import 'places_test.dart' show layer;

// Liikuntapaikat-kartta ladatulla kartalla (26.12.): lista, suodatin ja valitun tiedot. Kartta on testissä koottu yhden
// laatan PMTiles-tiedosto, paikat keksittyjä.

List<int> _varint(int v) => [for (; v >= 0x80; v >>= 7) v & 0x7f | 0x80, v];

/// Yhden laatan PMTiles v3 ilman pakkausta.
Uint8List _pmtiles(int z, int x, int y, List<int> tile, (double, double, double, double) bounds) {
  final dir = [1, ..._varint(zxyToTileId(z, x, y)), 1, ..._varint(tile.length), 1];
  final h = ByteData(127);
  for (final (i, c) in utf8.encode('PMTiles').indexed) {
    h.setUint8(i, c);
  }
  h.setUint8(7, 3);
  void u64(int at, int v) => h.setUint64(at, v, Endian.little);
  final data = 127 + dir.length;
  for (final (at, v) in [(8, 127), (16, dir.length), (24, data), (40, data), (56, data), (64, tile.length)]) {
    u64(at, v);
  }
  h
    ..setUint8(97, 1)
    ..setUint8(98, 1)
    ..setUint8(99, 1)
    ..setUint8(100, z)
    ..setUint8(101, z);
  final (w, s, e, n) = bounds;
  for (final (at, d) in [(102, w), (106, s), (110, e), (114, n)]) {
    h.setInt32(at, (d * 1e7).round(), Endian.little);
  }
  return Uint8List.fromList([...h.buffer.asUint8List(), ...dir, ...tile]);
}

void main() {
  const z = 15, x = 18659, y = 9300;
  late Directory tmp;

  setUp(() {
    PlacesScreen.drawMap = false;
    LipasData.override = lipasOf({});
    final n = 1 << z;
    double lat(num ty) {
      final m = math.pi * (1 - 2 * ty / n);
      return math.atan((math.exp(m) - math.exp(-m)) / 2) * 180 / math.pi;
    }

    double lon(num tx) => tx / n * 360 - 180;
    SharedPreferences.setMockInitialValues({'map_last_lat': lat(y + .5), 'map_last_lon': lon(x + .5)});
    tmp = Directory.systemTemp.createTempSync('places_screen');
    final tile = layer('pois', [
      ('fitness_station', '', 2048, 1900),
      ('beach', 'Testiranta', 900, 900),
      for (var i = 0; i < 12; i++) ('shelter', 'Laavu $i', 200 + i * 300, 3900),
    ]);
    File('${tmp.path}/testi.pmtiles')
        .writeAsBytesSync(_pmtiles(z, x, y, tile, (lon(x), lat(y + 1), lon(x + 1), lat(y))));
    MapStore.instance
      ..dirOverride = tmp
      ..catalog = null;
  });

  tearDown(() async {
    PlacesScreen.drawMap = true;
    LipasData.override = null;
    settings.placesHidden = {};
    await MapStore.instance.closeAll();
    MapStore.instance
      ..installed.clear()
      ..dirOverride = null;
    tmp.deleteSync(recursive: true);
  });

  Future<void> open(WidgetTester tester, {double scale = 1, Size size = const Size(360, 780)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const PlacesScreen(),
      ),
    );
    for (var i = 0; i < 1000 && find.text('Ulkokuntosali').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('lähin ensin, suodatin piilottaa ryhmän, valitun tiedot näkyvät myös vieritetystä listasta', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Ulkokuntosali'), findsOneWidget);
    expect(find.text('LÄHIMMÄT'), findsOneWidget, reason: 'etäisyydet omasta sijainnista');
    await tester.tap(find.byKey(const ValueKey('places_gym')));
    await tester.pump();
    expect(find.text('Ulkokuntosali'), findsNothing);
    expect(settings.placesHidden, {'gym'});

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pump();
    await tester.tap(find.byType(ListTile).hitTestable().last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Reittiohjeet').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('Sulje'));
    await tester.pump();
    expect(find.text('Reittiohjeet'), findsNothing);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('kartat poistettu Kartat-näkymässä: paluu latausohjeeseen', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('places_maps')));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Ladatut'), findsOneWidget);
    await tester.runAsync(() async {
      await MapStore.instance.closeAll();
      File('${tmp.path}/testi.pmtiles').deleteSync();
    });
    await tester.tap(find.byType(BackButton));
    for (var i = 0; i < 1000 && find.text('Lataa ensin kartta').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Lataa ensin kartta'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  /// Karttasovellukselle annetut osoitteet.
  List<String> launches(WidgetTester tester) {
    final urls = <String>[];
    const ch = MethodChannel('plugins.flutter.io/url_launcher');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, (call) async {
      if (call.method == 'launch') urls.add((call.arguments as Map)['url'] as String);
      return true;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, null));
    return urls;
  }

  testWidgets('reittiohjeet paikan kohdalle, tiedot nimellä; nimettömällä vain reittiohjeet', (tester) async {
    final urls = launches(tester);
    await open(tester);
    await tester.tap(find.text('Ulkokuntosali'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('placeInfo')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('placeRoute')));
    await tester.pump();
    expect(urls.single, matches(RegExp(r'^geo:([\d.]+,[\d.]+)\?q=\1\(Ulkokuntosali\)$')));
    await tester.tap(find.text('Testiranta'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('placeInfo')));
    await tester.pump();
    expect(urls.last, matches(RegExp(r'^geo:[\d.]+,[\d.]+\?q=Testiranta$')));
    await close(tester);
  });

  testWidgets('ilman karttaa: haku karttasovelluksessa ilman sijaintia', (tester) async {
    final urls = launches(tester);
    File('${tmp.path}/testi.pmtiles').deleteSync();
    tester.view.physicalSize = const Size(360, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: PlacesScreen()));
    for (var i = 0; i < 1000 && find.text('Lataa ensin kartta').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byKey(const ValueKey('placesFind_outdoor gym')));
    await tester.pump();
    expect(urls, ['geo:0,0?q=ulkokuntosali']);
    await close(tester);
  });

  testWidgets('oma alue löytyy puhelimen tietämästä karkeasta sijainnista ilman GPS:ää', (tester) async {
    const gps = MethodChannel('fi.somby.gievra/gpsctl'),
        perm = MethodChannel('flutter.baseflow.com/permissions/methods');
    final calls = <String>[];
    final mess = tester.binding.defaultBinaryMessenger;
    mess.setMockMethodCallHandler(gps, (call) async {
      calls.add(call.method);
      if (call.method != 'lastKnown') return null;
      final a = call.arguments as Map;
      expect(a['maxAgeMs'], const Duration(hours: 24).inMilliseconds);
      return {'t': 1, 'lat': 60.1, 'lon': 25.1, 'acc': 1500.0};
    });
    mess.setMockMethodCallHandler(perm, (call) async => call.method == 'requestPermissions' ? {5: 1} : 1);
    addTearDown(() {
      mess.setMockMethodCallHandler(gps, null);
      mess.setMockMethodCallHandler(perm, null);
    });
    SharedPreferences.setMockInitialValues({});
    lastLocationDir = Directory.systemTemp.createTempSync('sijainti');
    addTearDown(() {
      lastLocationDir!.deleteSync(recursive: true);
      lastLocationDir = null;
    });
    File('${tmp.path}/testi.pmtiles').deleteSync();
    await tester.pumpWidget(const MaterialApp(home: PlacesScreen()));
    for (var i = 0; i < 1000 && find.text('Lataa ensin kartta').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byKey(const ValueKey('placesFindArea')));
    // Myös karttaluettelon haku (testissä ei verkkoa) loppuun, ettei se jää kesken seuraavaan testiin.
    await tester.pump();
    for (var i = 0; i < 1000 && find.text('Karttaluetteloa ei saatu. Tarkista verkkoyhteys.').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Karttaluetteloa ei saatu. Tarkista verkkoyhteys.'), findsOneWidget);
    expect(calls, ['lastKnown'], reason: 'GPS-palvelua ei käynnistetä');
    expect(File('${lastLocationDir!.path}/laite/sijainti.txt').readAsStringSync(), '60.1\n25.1\n');
    expect((await SharedPreferences.getInstance()).getDouble('map_last_lat'), isNull);
    await close(tester);
  });

  testWidgets('puhelimen sijainti pois päältä: syy heti ja asetuksiin, ei minuutin odotusta', (tester) async {
    const gps = MethodChannel('fi.somby.gievra/gpsctl'),
        perm = MethodChannel('flutter.baseflow.com/permissions/methods');
    final calls = <String>[];
    final mess = tester.binding.defaultBinaryMessenger;
    mess.setMockMethodCallHandler(gps, (call) async {
      calls.add(call.method);
      return call.method == 'enabled' ? false : null;
    });
    mess.setMockMethodCallHandler(perm, (call) async => call.method == 'requestPermissions' ? {5: 1} : 1);
    addTearDown(() {
      mess.setMockMethodCallHandler(gps, null);
      mess.setMockMethodCallHandler(perm, null);
    });
    SharedPreferences.setMockInitialValues({});
    File('${tmp.path}/testi.pmtiles').deleteSync();
    await tester.pumpWidget(const MaterialApp(home: PlacesScreen()));
    for (var i = 0; i < 1000 && find.text('Lataa ensin kartta').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byKey(const ValueKey('placesFindArea')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Sijainti on pois päältä puhelimen asetuksista.'), findsOneWidget);
    expect(find.text('Etsi oma alueeni'), findsOneWidget, reason: 'haku päättyi');
    await tester.tap(find.text('Avaa sijaintiasetukset'));
    await tester.pump();
    expect(calls, ['lastKnown', 'enabled', 'settings']);
    await close(tester);
  });

  testWidgets('Suomessa paikat listana ilman karttaa: kotisivu, reitin pituus ja latauksen tarjous', (tester) async {
    final urls = launches(tester);
    LipasData.override = lipasOf({
      '240,50': [
        'P\tpitch\ttennis\t6010500\t2510000\tTestikenttä\thttps://example.invalid/kentta',
        'L\t7\tski_track\t5200\tTestilatu\t\t${encode([(60.12, 25.10), (60.13, 25.20)])}',
      ],
    });
    SharedPreferences.setMockInitialValues({'map_last_lat': 60.1, 'map_last_lon': 25.1});
    File('${tmp.path}/testi.pmtiles').deleteSync();
    tester.view.physicalSize = const Size(360, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: PlacesScreen()));
    for (var i = 0; i < 1000 && find.text('Testikenttä').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Lataa ensin kartta'), findsNothing);
    expect(find.text('Hiihtolatu, 5,2 km'), findsOneWidget);
    expect(find.text('LÄHIMMÄT'), findsOneWidget);
    expect(find.text('Tämän alueen karttaa ei ole ladattu'), findsOneWidget);
    await tester.tap(find.text('Testikenttä'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('placeWww')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('placeRoute')));
    await tester.pump();
    expect(urls.first, 'https://example.invalid/kentta');
    expect(urls.last, startsWith('geo:60.105000,25.100000?q=60.105000,25.100000('));
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('kaikki ryhmät pois: neuvo tyhjän listan sijaan', (tester) async {
    await open(tester);
    settings.placesHidden = {'gym', 'games', 'swim', 'hike', 'routes', 'winter'};
    settings.togglePlaces('gym');
    settings.togglePlaces('gym');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Valitse ylhäältä, mitä paikkoja näytetään.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('suuri teksti ja vaakanäyttö mahtuvat, myös paikka valittuna', (tester) async {
    for (final (scale, size) in [
      (2.0, const Size(320, 640)),
      (1.0, const Size(780, 360)),
      (2.0, const Size(780, 360)),
    ]) {
      await open(tester, scale: scale, size: size);
      expect(tester.takeException(), isNull, reason: '$scale $size');
      await tester.tap(find.byType(ListTile).hitTestable().first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: '$scale $size valittuna');
      await close(tester);
    }
  });
}
