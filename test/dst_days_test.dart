import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/health.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/program.dart';
import 'package:treenipaivakirja/running.dart';
import 'package:treenipaivakirja/ui/health_import.dart';
import 'package:treenipaivakirja/ui/widgets.dart' show shortDate;

// Kesäaikasiirtymän päivät (23 ja 25 h): 24 tunnin lisäys siirsi kellonaikaa, joten yön yli kirjattu liikunta sai
// tunnin liikaa tai liian vähän, Health Connect -listan nuolet ohittivat päivän tai jäivät samaan, ja koko päivän
// haku päättyi väärään kellonaikaan (yötesti 3.12.2026). Erottuu vain aikavyöhykkeellä, jossa on kesäaika.
void main() {
  final days = [DateTime(2027, 3, 28), DateTime(2027, 10, 31), DateTime(2026, 10, 25), DateTime(2026, 12, 3)];

  test('sameClock: sama kellonaika seuraavana ja edellisenä päivänä', () {
    for (final d in days) {
      final late = DateTime(d.year, d.month, d.day, 23, 30);
      expect(sameClock(late, 1), DateTime(d.year, d.month, d.day + 1, 23, 30));
      expect(sameClock(sameClock(late, 1), -1), late);
      final end = DateTime(d.year, d.month, d.day, 0, 10);
      expect(sameClock(end, 1).difference(late).inMinutes, 40, reason: '$d');
    }
  });

  test('workoutWindow ilman alkuaikaa: puoliyöstä puoliyöhön', () {
    for (final d in days) {
      final (a, b, known) = workoutWindow(Workout(date: d, title: 'Kävely', activity: 'Kävely'));
      expect((a, b, known), (d, DateTime(d.year, d.month, d.day + 1), false));
    }
  });

  test('Talvella alkanut ohjelma: kesän maanantai kuuluu omaan viikkoonsa', () {
    final p = Program(
      goal: 'lihaskasvu',
      experience: 'keski',
      days: 3,
      minutes: 60,
      start: DateTime(2027, 3, 1),
      deloadEvery: 5,
    );
    expect(p.weekOf(DateTime(2027, 3, 28)), 3);
    expect(p.weekOf(DateTime(2027, 3, 29)), 4, reason: 'maanantai siirtymän jälkeen');
    expect(p.weekOf(DateTime(2027, 4, 5)), 5);
  });

  test('Juoksun viikot: siirtymän jälkeinen maanantai uudella viikolla', () {
    final run = Workout(date: DateTime(2027, 3, 29), title: 'Juoksu', activity: 'Juoksu')
      ..distanceKm = 5
      ..seconds = 1800;
    final weeks = runWeeks([run], DateTime(2027, 3, 31), n: 4);
    expect([for (final w in weeks) w.km], [0, 0, 0, 5]);
  });

  test('Tauon päivät siirtymän yli', () {
    expect(Pause(DateTime(2026, 3, 27), 'loma', DateTime(2026, 3, 31)).days, 5);
  });

  testWidgets('Health Connect -lista: nuolet siirtyvät päivän kerrallaan talviaikaan siirryttäessä', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(home: HealthImportScreen(day: DateTime(2026, 10, 24))));
    await tester.pump();
    for (final (tip, day) in [
      ('Seuraava päivä', 25),
      ('Seuraava päivä', 26),
      ('Edellinen päivä', 25),
      ('Edellinen päivä', 24),
    ]) {
      await tester.tap(find.byTooltip(tip));
      await tester.pump();
      expect(find.textContaining(shortDate(DateTime(2026, 10, day))), findsOneWidget, reason: '$tip → $day.10.');
    }
  });
}
