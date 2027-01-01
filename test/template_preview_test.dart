import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/program.dart';
import 'package:treenipaivakirja/ui/program_template.dart';

// Jaetun ohjelman esikatselu näyttää muistiinpanot ennen hyväksymistä (käyttäjä 1.1.2027). Keksitty ohjelma.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    settings.program = null;
  });
  tearDown(() => settings.program = null);

  Program program({List<String> notes = const [], String? note}) => Program(
    goal: 'voima',
    experience: 'keski',
    days: 1,
    minutes: 60,
    start: DateTime(2026, 11, 2),
    deloadEvery: 0,
    notes: [...notes],
    plan: [
      PlanDay('Koko keho A', [PlanItem('Penkkipunnerrus', 'VT', 3, 5, 5, '1–2', 180, note: note)]),
    ],
  );

  Future<List<bool>> open(WidgetTester tester, Program p) async {
    final out = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () async => out.add(await importTemplate(c, text: programToTemplate(p, name: 'Lahja'))),
              child: const Text('avaa'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('avaa'));
    await tester.pumpAndSettle();
    return out;
  }

  testWidgets('muistiinpanot näkyvät; Peruuta ei ota ohjelmaa käyttöön', (tester) async {
    final out = await open(tester, program(notes: ['Soita numeroon 000', 'Toinen huomio'], note: 'Kapea ote'));
    expect(find.text('Lahja'), findsOneWidget);
    expect(find.text('Muistiinpanot'), findsOneWidget);
    expect(find.textContaining('Soita numeroon 000'), findsOneWidget);
    expect(find.textContaining('Toinen huomio'), findsOneWidget);
    expect(find.textContaining('Kapea ote'), findsOneWidget, reason: 'liikkeen oma muistiinpano');
    await tester.tap(find.text('Peruuta'));
    await tester.pumpAndSettle();
    expect(out, [false]);
    expect(settings.program, isNull);
  });

  testWidgets('ilman muistiinpanoja ei otsikkoa', (tester) async {
    await open(tester, program());
    expect(find.text('Muistiinpanot'), findsNothing);
  });

  testWidgets('pitkät muistiinpanot kapealla näytöllä ja suurella tekstillä vierivät', (tester) async {
    tester.view.physicalSize = const Size(320, 560);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, program(notes: [for (var i = 0; i < 30; i++) 'Pitkä muistiinpano numero $i, jossa on tekstiä']));
    expect(tester.takeException(), isNull);
    expect(find.text('Peruuta').hitTestable(), findsOneWidget);
  });
}
