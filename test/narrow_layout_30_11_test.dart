import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/import_export.dart' show ImportResult;
import 'package:treenipaivakirja/l10n.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/ui/import_export.dart' show ImportExportScreen;
import 'package:treenipaivakirja/ui/watch.dart';
import 'package:treenipaivakirja/ui/widgets.dart' show ScrollSafeArea;

// Yötestin 30.11. päätökset (käyttäjä 30.11.): kapealla rivillä tekstikoolla 2,0 Health Connect -painike siirtyy
// "Kellon tiedot" -otsikon alle (ennen "WATC⏎H⏎DATA"), ja alapaneelit vierivät, kun ruutua on vähän
// (puoliksi taitettu Flip). Keksityt tiedot.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpScaled(WidgetTester tester, Widget child, {Size size = const Size(360, 800)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
          child: c!,
        ),
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets('Kellon tiedot: otsikko yhdellä rivillä, painike sen alla', (tester) async {
    final w = Workout(date: DateTime(2026, 11, 20), title: 'Koko keho A');
    await pumpScaled(
      tester,
      SingleChildScrollView(
        child: WatchCard(w: w, onChanged: () {}),
      ),
    );
    final head = find.text('KELLON TIEDOT');
    final button = find.text('Health Connect');
    expect(head, findsOneWidget);
    expect(button, findsOneWidget);
    // Yksi rivi: korkeus noin yhden rivin (12 × 2 = 24 px fontti), ei kolmea.
    expect(tester.getSize(head).height, lessThan(40));
    expect(tester.getTopLeft(button).dy, greaterThan(tester.getBottomLeft(head).dy - 1));
    expect(tester.takeException(), isNull);
  });

  // Painike oli kiinni otsikossa (rivi kutistui sisältönsä levyiseksi; käyttäjä 2.12.).
  for (final withDuration in [false, true]) {
    testWidgets('Kellon tiedot: tavallisella tekstillä painike kortin oikeassa reunassa (kesto $withDuration)', (
      tester,
    ) async {
      final w = Workout(date: DateTime(2026, 11, 20), title: 'Koko keho A');
      tester.view.physicalSize = const Size(700, 800); // testifontti on leveä
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WatchCard(w: w, onChanged: () {}, withDuration: withDuration),
          ),
        ),
      );
      final head = tester.getRect(find.text('KELLON TIEDOT'));
      final button = tester.getRect(find.byWidgetPredicate((x) => x is FilledButton));
      final card = tester.getRect(find.byType(WatchCard));
      expect(button.left - head.right, greaterThanOrEqualTo(8));
      expect(button.right, closeTo(card.right, 1));
      expect(button.overlaps(head), isFalse);
      expect(button.top, lessThan(head.bottom));
    });
  }

  // Salitreenissä painike oli kiinni ruuduissa, ja ruudut olivat isolla tekstillä eri korkuiset (yötesti 3.12.).
  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('Kellon tiedot: väli painikkeen ja ruutujen välissä, samankorkuiset ruudut ($scale)', (tester) async {
      final w = Workout(date: DateTime(2026, 11, 20), title: 'Koko keho A');
      tester.view.physicalSize = const Size(700, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, c) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: c!,
          ),
          home: Scaffold(
            body: WatchCard(w: w, onChanged: () {}, withDuration: true),
          ),
        ),
      );
      final boxes = [
        for (final l in ['kesto', 'kalorit', 'keskisyke', 'maksimisyke'])
          tester.getRect(find.ancestor(of: find.text(l), matching: find.byType(InkWell)).first),
      ];
      final button = tester.getRect(find.byWidgetPredicate((x) => x is FilledButton));
      expect(boxes.first.top - button.bottom, greaterThanOrEqualTo(6));
      for (final b in boxes) {
        expect(b.height, closeTo(boxes.first.height, .5));
        expect(b.top, closeTo(boxes.first.top, .5));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Alapaneeli vierii matalassa ikkunassa (Flex-tila)', (tester) async {
    await pumpScaled(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            builder: (_) => ScrollSafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [for (var i = 0; i < 12; i++) ListTile(title: Text('Vaihtoehto $i'))],
              ),
            ),
          ),
          child: const Text('avaa'),
        ),
      ),
      size: const Size(360, 380),
    );
    await tester.tap(find.text('avaa'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Vaihtoehto 11'), 100, scrollable: find.byType(Scrollable).last);
    expect(find.text('Vaihtoehto 11').hitTestable(), findsOneWidget);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('Tuonnin yhteenveto (en, $scale): "Date range" ei katkea, ei ylivuotoa', (tester) async {
      final po = {
        for (final l in ['en']) l: parsePo(File('assets/l10n/$l.po').readAsStringSync()),
      };
      debugSetCatalog('en', po['en']!, english: po['en']);
      addTearDown(() {
        debugSetCatalog('fi', const {});
        store.workouts = [];
      });
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.7;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, c) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: c!,
          ),
          home: ImportExportScreen(),
        ),
      );
      await tester.pump();
      (tester.state(find.byType(ImportExportScreen)) as dynamic).previewForTest(
        ImportResult(
          source: 'Gievra',
          workouts: [
            Workout(date: DateTime(2026, 10, 1), title: 'Koko keho A'),
            Workout(date: DateTime(2026, 11, 23), title: 'Koko keho B'),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final label = find.text('Date range');
      expect(label, findsOneWidget);
      expect(tester.getSize(label).height, lessThan(14 * scale * 1.6), reason: 'yksi rivi');
    });
  }
}
