import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/maps/lipas.dart';
import 'package:treenipaivakirja/maps/map_store.dart';
import 'package:treenipaivakirja/ui/drawer.dart';

import 'lipas_test.dart' show lipasOf;

// Lisää-välilehti, malli A (26.12.): Liikuntapaikat-kortti, ruudut ja lista.

void main() {
  late Directory tmp;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    settings.trainMode = 'both';
    LipasData.override = lipasOf({});
    tmp = Directory.systemTemp.createTempSync('more_test');
    MapStore.instance
      ..dirOverride = tmp
      ..catalog = null;
  });
  tearDown(() {
    settings.trainMode = 'both';
    settings.injuries = [];
    LipasData.override = null;
    MapStore.instance
      ..dirOverride = null
      ..catalog = null;
    tmp.deleteSync(recursive: true);
  });

  Future<void> pump(WidgetTester tester, {double scale = 1, Size size = const Size(360, 780)}) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
          child: const MoreScreen(),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('kaikki kohdat näkyvät, ja pelkällä salilla Liikuntapaikat ilman Kartat-ruutua', (tester) async {
    settings.trainMode = 'both';
    await pump(tester);
    for (final s in ['Liikuntapaikat', 'Vammatila', 'Tauko', 'Kartat', 'Varmuuskopio', 'Asetukset']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(find.byKey(const ValueKey('moreReport')), findsOneWidget);
    // Kahvi alimpana.
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pump();
    final coffee = tester.getTopLeft(find.byKey(const ValueKey('moreCoffee'))).dy;
    expect(coffee, greaterThan(tester.getBottomLeft(find.text('Tietoa, palaute ja tuki')).dy));
    settings.trainMode = 'gym';
    await tester.pumpWidget(const SizedBox());
    await pump(tester);
    expect(find.text('Liikuntapaikat'), findsOneWidget);
    expect(find.text('Kartat'), findsNothing);
    expect(find.text('Varmuuskopio'), findsOneWidget);
  });

  testWidgets('vammatila näkyy ruudussa käytössä olevana', (tester) async {
    settings.injuries = ['polvi_etu'];
    await pump(tester);
    expect(find.text('Käytössä'), findsOneWidget);
    expect(find.text('1 alue valittuna'), findsOneWidget);
  });

  testWidgets('suuri teksti ja kapea näyttö mahtuvat kaikilla kielillä', (tester) async {
    addTearDown(() => tester.runAsync(() => settings.setLang('fi')));
    settings.injuries = ['polvi_etu'];
    for (final lang in ['fi', 'en', 'se']) {
      await tester.runAsync(() => settings.setLang(lang));
      for (final scale in [1.0, 1.3, 2.0]) {
        await tester.pumpWidget(const SizedBox());
        await pump(tester, scale: scale, size: const Size(320, 640));
        expect(tester.takeException(), isNull, reason: '$lang $scale');
        await tester.drag(find.byType(ListView), const Offset(0, -2000));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$lang $scale lopussa');
      }
    }
  });

  testWidgets('Liikuntapaikat ilman karttoja: oma alue ja koko ennen latausta', (tester) async {
    SharedPreferences.setMockInitialValues({'map_last_lat': 60.1, 'map_last_lon': 25.1});
    MapStore.instance.catalog = MapCatalog.fromJson(
      jsonDecode(
        jsonEncode({
          'format': 1,
          'tag': 'kartat-testi',
          'osmDate': '2026-11-07',
          'base': 'https://example.invalid/kartat/',
          'overview': {'file': 'yleiskartta.pmtiles', 'size': 109000000, 'sha256': '0' * 64},
          'all': {'file': 'suomi.pmtiles', 'size': 900000000, 'sha256': '0' * 64},
          'regions': ['Testimaakunta'],
          'packs': [
            {
              'id': 'testila',
              'name': 'Testilä',
              'file': 'testila.pmtiles',
              'region': 'Testimaakunta',
              'size': 15000000,
              'sha256': '0' * 64,
              'bbox': [25.0, 60.0, 25.5, 60.3],
              'shape': [
                [
                  [25.0, 60.0],
                  [25.5, 60.0],
                  [25.5, 60.3],
                  [25.0, 60.3],
                  [25.0, 60.0],
                ],
              ],
            },
          ],
        }),
      ) as Map<String, dynamic>,
    );
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('morePlaces')));
    for (var i = 0; i < 1000 && find.text('Lataa ensin kartta').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Lataa ensin kartta'), findsOneWidget);
    expect(find.textContaining('Lataa Testilä · 15 Mt'), findsOneWidget);
    expect(find.text('Valitse kartat itse'), findsOneWidget);
    // Ladattujen karttojen hallinta myös pelkällä salilla, kun Kartat-ruutua ei ole valikossa.
    expect(find.byKey(const ValueKey('places_maps')).hitTestable(), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Lataa ensin kartta'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
