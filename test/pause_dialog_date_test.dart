import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/l10n.dart';
import 'package:treenipaivakirja/ui/drawer.dart' show showPauseDialog;

// Tauon paneelin päivämäärät kielen muodossa: englanniksi M/D/YYYY kuten muualla sovelluksessa, ei 1.12.2026
// (yötesti 1.12. Samsung en). Keksitty tauko.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    settings.pauses = [];
    debugSetCatalog('fi', const {});
  });

  Future<void> open(WidgetTester tester, Pause p) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => showPauseDialog(c, edit: p),
              child: const Text('x'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('x'));
    await tester.pumpAndSettle();
  }

  testWidgets('Englanniksi M/D/YYYY', (tester) async {
    final en = parsePo(File('assets/l10n/en.po').readAsStringSync());
    debugSetCatalog('en', en, english: en);
    final p = Pause(DateTime(2026, 11, 30), 'loma', DateTime(2026, 12, 3));
    settings.pauses = [p];
    await open(tester, p);
    expect(find.text('11/30/2026'), findsOneWidget);
    expect(find.text('12/3/2026'), findsOneWidget);
    expect(find.text('30.11.2026'), findsNothing);
  });

  testWidgets('Suomeksi ennallaan D.M.YYYY', (tester) async {
    final p = Pause(DateTime(2026, 11, 30), 'loma', DateTime(2026, 12, 3));
    settings.pauses = [p];
    await open(tester, p);
    expect(find.text('30.11.2026'), findsOneWidget);
    expect(find.text('3.12.2026'), findsOneWidget);
  });
}
