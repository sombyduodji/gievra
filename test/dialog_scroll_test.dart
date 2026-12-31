import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/program.dart';
import 'package:treenipaivakirja/ui/home_settings.dart';
import 'package:treenipaivakirja/ui/program_template.dart';
import 'package:treenipaivakirja/ui/running_screen.dart';

// Yötesti 31.12.: tekstikenttäikkunat ylittivät tilansa suurella tekstillä, kun näppäimistö oli auki, ja Juoksun kehitys
// -kaavion kaksinumeroinen luku jakautui kahdelle riville. Keksityt tiedot.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<BuildContext> open(WidgetTester tester, Size size, {double keyboard = 0, Widget? home}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: home ?? const Scaffold(body: Text('pohja')),
      ),
    );
    return home == null ? tester.element(find.text('pohja')) : tester.element(find.byWidget(home));
  }

  testWidgets('Askeltavoite mahtuu suurella tekstillä näppäimistön kanssa ja tallentuu', (tester) async {
    final c = await open(tester, const Size(360, 640), keyboard: 280);
    int? got;
    editStepsGoal(c, 8000).then((v) => got = v);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byKey(const ValueKey('stepsGoalField')), '9000');
    await tester.ensureVisible(find.byKey(const ValueKey('stepsGoalSave')));
    await tester.tap(find.byKey(const ValueKey('stepsGoalSave')));
    await tester.pumpAndSettle();
    expect(got, 9000);
  });

  testWidgets('Ohjelmapohjan tallennus mahtuu suurella tekstillä näppäimistön kanssa', (tester) async {
    final c = await open(tester, const Size(360, 640), keyboard: 280);
    exportTemplate(
      c,
      generateProgram(goal: 'lihaskasvu', experience: 'keski', days: 3, minutes: 60, injuries: const []),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Juoksun kehitys: kaksinumeroinen viikkomatka pysyy yhdellä rivillä', (tester) async {
    final today = dateOnly(DateTime.now());
    store.workouts = [
      for (final d in [0, 7, 14])
        Workout(date: addDays(today, -d), title: 'Juoksu', activity: 'Juoksu')
          ..distanceKm = 13
          ..seconds = 4600,
    ];
    addTearDown(() => store.workouts = []);
    await open(tester, const Size(320, 1400), home: const RunningScreen());
    await tester.pumpAndSettle();
    expect(find.text('13'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
