import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/hr_calc.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/ui/watch.dart';

// Kellon tietojen käsin syöttö: mahdoton syke ei mene läpi (yötesti 21.11., Nothing: keskisyke 999 näytti
// "Rasitus: kova, 558 % maksimisykkeestä"). 0 tyhjentää edelleen. Keksityt tiedot.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Keskisyke 999 hylätään, 150 ja 0 käyvät', (tester) async {
    final w = Workout(date: DateTime(2026, 11, 20), title: 'Koripallo', activity: 'Koripallo', session: 2)
      ..seconds = 3600;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WatchCard(w: w, onChanged: () {}),
        ),
      ),
    );
    Future<void> enter(String v) async {
      await tester.tap(find.text('keskisyke'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), v);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    await enter('999');
    expect(find.text('Sallittu 0–250'), findsOneWidget, reason: 'ikkuna jää auki ja kertoo rajat');
    expect(w.hrAvg, isNull);
    await tester.tap(find.text('Peruuta'));
    await tester.pumpAndSettle();
    await enter('150');
    expect((w.hrAvg, w.hrSource), (150, 'käsin'));
    await enter('0');
    expect((w.hrAvg, w.hrSource), (null, null), reason: 'tyhjennetty syke ei ole käsin kirjattu (yötesti 21.11.)');
  });

  test('Sykkeen lähde tyhjennyksen jälkeen: jäljelle jäävä arvo tai käyrä säilyttää omansa', () {
    Workout w({int? avg, int? max, String? source, bool curve = false}) =>
        Workout(date: DateTime(2026, 11, 20), title: 'Koripallo', activity: 'Koripallo')
          ..hrAvg = avg
          ..hrMax = max
          ..hrSource = source
          ..hrSeries = curve ? HrSeries(DateTime(2026, 11, 20, 18), 5, [120, 130, 140]) : null;
    expect(hrSourceAfterEdit(w(avg: 140, source: 'kello'), 140), 'käsin');
    expect(hrSourceAfterEdit(w(max: 170, source: 'kello'), null), 'kello');
    expect(hrSourceAfterEdit(w(avg: 140, source: 'käsin'), null), 'käsin');
    expect(hrSourceAfterEdit(w(source: 'sykevyö', curve: true), null), 'sykevyö');
    expect(hrSourceAfterEdit(w(source: 'käsin', curve: true), null), isNull);
    expect(hrSourceAfterEdit(w(source: 'kello'), null), isNull);
  });
}
