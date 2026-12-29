import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/ui/set_logger.dart';
import 'package:treenipaivakirja/ui/workout.dart';

// Yötesti 29.12. (monkey): treeninäkymä sulkeutui sarjanäkymän alta, ja sarjanäkymästä palattaessa se kutsui
// setStatea sulkeutumisensa jälkeen (käsittelemätön poikkeus). Keksitty treeni.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => store.workouts = []);

  testWidgets('Treeni sulkeutuu sarjanäkymän alta: paluu ilman poikkeusta', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey: nav, home: const Text('koti')));
    final w = Workout(date: DateTime(2026, 11, 16), title: 'Treeni');
    final route = MaterialPageRoute<void>(builder: (_) => WorkoutScreen(workout: w));
    nav.currentState!.push(route);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('addExercise')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'maastaveto');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maastaveto').first);
    await tester.pumpAndSettle();
    expect(find.byType(SetLoggerScreen), findsOneWidget);
    nav.currentState!.removeRoute(route);
    await tester.pumpAndSettle();
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('koti'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
