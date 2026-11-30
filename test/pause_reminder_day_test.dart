import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/models.dart' show dateOnly;
import 'package:treenipaivakirja/ui/widgets.dart' show PauseReminder;

// Tauon muistutus treenin muokkauksessa vain, jos treenin päivä osuu taukoon; päivän numero treenin päivästä
// (yötesti 30.11.: 28.11. treenissä näkyi 30.11. alkanut loma). Keksitty tauko.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => settings.pauses = []);

  Future<void> show(WidgetTester tester, DateTime? day) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: PauseReminder(day: day)),
    ),
  );

  testWidgets('Ennen taukoa tehty treeni: ei muistutusta', (tester) async {
    final today = dateOnly(DateTime.now());
    settings.pauses = [Pause(today, 'loma')];
    await show(tester, today.subtract(const Duration(days: 2)));
    expect(find.byKey(const ValueKey('pauseReminder')), findsNothing);
  });

  testWidgets('Tauon aikana tehty treeni: muistutus ja sen päivän numero', (tester) async {
    final today = dateOnly(DateTime.now());
    settings.pauses = [Pause(today.subtract(const Duration(days: 3)), 'sairas')];
    await show(tester, today.subtract(const Duration(days: 1)));
    expect(find.textContaining('3. päivä'), findsOneWidget);
    await show(tester, null);
    expect(find.textContaining('4. päivä'), findsOneWidget);
  });
}
