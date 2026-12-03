import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/l10n.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/ui/drawer.dart';

/// Päällekkäinen tauko kysyy ennen kuin aiempi poistuu (käyttäjä 3.12.).
void main() {
  final today = dateOnly(DateTime.now());
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    debugSetCatalog('fi', const {});
    settings.pauses = [];
  });
  tearDown(() => settings.pauses = []);

  Future<void> open(WidgetTester tester, {Pause? edit}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showPauseDialog(context, edit: edit),
              child: const Text('avaa'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('avaa'));
    await tester.pumpAndSettle();
  }

  testWidgets('uusi tauko: Peruuta säilyttää vanhan, Korvaa vaihtaa; kaksoisnapautus ei ohita kysymystä', (
    tester,
  ) async {
    settings.startPause('loma', addDays(today, -2), addDays(today, 3));
    await open(tester);
    final save = find.byKey(const ValueKey('pauseSave'));
    await tester.tap(save);
    await tester.tap(save, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Korvataanko aiempi tauko?'), findsOneWidget);
    expect(settings.pauses.single.reason, 'loma');
    await tester.tap(find.text('Peruuta').last);
    await tester.pumpAndSettle();
    expect(save, findsOneWidget, reason: 'takaisin taukoikkunaan');
    expect(settings.pauses.single.reason, 'loma');
    await tester.tap(save);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pauseReplace')));
    await tester.pumpAndSettle();
    expect(settings.pauses.single.reason, 'sairas');
    expect(find.text('avaa'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('ei päällekkäisyyttä: ei kysymystä (uusi tauko ja oman tauon muokkaus)', (tester) async {
    settings.startPause('loma', addDays(today, 7), addDays(today, 13));
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('pauseSave')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(settings.pauses.length, 2);
    await open(tester, edit: settings.pauses.last);
    await tester.tap(find.byKey(const ValueKey('pauseSave')));
    await tester.pumpAndSettle();
    expect(find.text('Korvataanko aiempi tauko?'), findsNothing);
    expect(settings.pauses.length, 2, reason: 'päivät ennallaan: sairastauko säilyy');
  });

  testWidgets('muokkaus toisen tauon päälle kysyy', (tester) async {
    settings.pauses = [
      Pause(addDays(today, -1), 'sairas', addDays(today, 3)),
      Pause(addDays(today, 7), 'loma', addDays(today, 13)),
    ];
    await open(tester, edit: settings.pauses.first);
    await tester.tap(find.byKey(const ValueKey('pauseEndClear')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pauseSave')));
    await tester.pumpAndSettle();
    expect(find.text('Korvataanko aiempi tauko?'), findsOneWidget);
    expect(find.textContaining('🏖'), findsWidgets);
  });
}
