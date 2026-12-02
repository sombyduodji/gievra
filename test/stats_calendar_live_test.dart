import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/ui/stats_tabs.dart' show CalendarTab;

// Tilastot › Kalenteri päivittyy heti, kun tauko aloitetaan tai treeni tallennetaan (yötesti 2.12. OnePlus: loma
// näkyi kalenterissa vasta sovelluksen uudelleenkäynnistyksen jälkeen). Keksityt tiedot.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    settings.pauses = [];
    store.workouts = [];
  });

  Future<void> show(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: CalendarTab())));
    await tester.pump();
  }

  testWidgets('Aloitettu tauko näkyy kalenterissa heti', (tester) async {
    await show(tester);
    expect(find.bySemanticsLabel(RegExp('Loma')), findsNothing);
    settings.startPause('loma', DateTime.now());
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp('Loma')), findsWidgets);
  });

  testWidgets('Uusi treeni näkyy kalenterissa heti', (tester) async {
    await show(tester);
    expect(find.bySemanticsLabel(RegExp('tänään: Salitreeni')), findsNothing);
    store.workouts.add(
      Workout(date: dateOnly(DateTime.now()), title: 'A')
        ..exercises.add(ExerciseEntry('Takakyykky', [SetEntry(100, 5)])),
    );
    store.notifyListeners();
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp('tänään: Salitreeni')), findsOneWidget);
  });
}
