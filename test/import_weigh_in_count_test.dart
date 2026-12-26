import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/body.dart';
import 'package:treenipaivakirja/import_export.dart';
import 'package:treenipaivakirja/l10n.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/ui/import_export.dart';

// Tuonnin yhteenveto: yksikkö ja monikko treeneille ja punnituksille (yötesti 17.12.: "1 punnitusta",
// "1 weigh-ins"). Keksityt tiedot.
void main() {
  final po = {
    for (final l in ['en', 'se']) l: parsePo(File('assets/l10n/$l.po').readAsStringSync()),
  };
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    debugSetCatalog('fi', const {});
    store.workouts = [];
    settings.body = BodyLog();
  });

  ImportResult result(int workouts, int weighIns) => ImportResult(
    source: 'FitNotes',
    workouts: [for (var i = 0; i < workouts; i++) Workout(date: DateTime(2020, 3, 2 + i), title: 'Treeni')],
    bodyMd: '---\n---\n${[for (var i = 0; i < weighIns; i++) '- 2020-03-${10 + i}: 80 kg'].join('\n')}\n',
  );

  Future<void> open(WidgetTester tester, ImportResult r) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    final onError = FlutterError.onError;
    FlutterError.onError = (d) => d.toString().contains('overflowed') ? null : onError?.call(d);
    addTearDown(() => FlutterError.onError = onError);
    await tester.pumpWidget(MaterialApp(home: ImportExportScreen()));
    await tester.pump();
    (tester.state(find.byType(ImportExportScreen)) as dynamic).previewForTest(r);
    await tester.pumpAndSettle();
  }

  const expected = {
    'fi': {
      (1, 1): 'Tuodaan 1 uusi treeni ja 1 punnitus.',
      (1, 2): 'Tuodaan 1 uusi treeni ja 2 punnitusta.',
      (2, 1): 'Tuodaan 2 uutta treeniä ja 1 punnitus.',
      (2, 2): 'Tuodaan 2 uutta treeniä ja 2 punnitusta.',
    },
    'en': {
      (1, 1): 'Importing 1 new workout and 1 weigh-in.',
      (1, 2): 'Importing 1 new workout and 2 weigh-ins.',
      (2, 1): 'Importing 2 new workouts and 1 weigh-in.',
      (2, 2): 'Importing 2 new workouts and 2 weigh-ins.',
    },
    'se': {
      (1, 1): 'Vižžojuvvojit 1 ođđa hárjehallan ja 1 deaddovihkken.',
      (1, 2): 'Vižžojuvvojit 1 ođđa hárjehallan ja 2 deaddovihkkema.',
      (2, 1): 'Vižžojuvvojit 2 ođđa hárjehallama ja 1 deaddovihkken.',
      (2, 2): 'Vižžojuvvojit 2 ođđa hárjehallama ja 2 deaddovihkkema.',
    },
  };

  for (final l in expected.keys) {
    testWidgets('Tuonnin yhteenveto ($l): yksikkö ja monikko', (tester) async {
      debugSetCatalog(l, l == 'fi' ? const {} : po[l]!, english: po['en']);
      for (final MapEntry(key: (w, b), value: text) in expected[l]!.entries) {
        await open(tester, result(w, b));
        expect(find.text(text), findsOneWidget, reason: '$w treeniä, $b punnitusta');
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('Esikatselun liikuntarivi: ilman matkaa ei "0 km" (yötesti 19.12.)', (tester) async {
    Workout walk(int day, double? km) => Workout(date: DateTime(2020, 4, day), title: 'Kävely')
      ..activity = 'Kävely'
      ..distanceKm = km;
    await open(tester, ImportResult(source: 'Gievra', workouts: [walk(1, null)]));
    expect(find.text('1'), findsWidgets);
    expect(find.textContaining('km'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await open(tester, ImportResult(source: 'Gievra', workouts: [walk(1, null), walk(2, 3.25)]));
    expect(find.text('2 · 3,3 km'), findsOneWidget);
  });
}
