import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/ui/activity.dart';
import 'package:treenipaivakirja/ui/widgets.dart';
import 'package:treenipaivakirja/ui/workout.dart';

import 'test_fonts.dart';

// Suurin teksti (2,0) kapealla näytöllä: sana tai luku ei katkea keskeltä, eikä liikkeen nimestä jää vain "…"
// (kokonaistesti 2.1.2027, OnePlus: "Penkkipunne⏎rrus", "08.00–0⏎9.06", "🏆 …").
void main() {
  final day = addDays(dateOnly(DateTime.now()), -2);
  setUpAll(loadRoboto);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    settings
      ..started = true
      ..introDone = true
      ..program = null;
  });
  tearDown(() => store.workouts = []);

  List<String> broken(WidgetTester tester) {
    final out = <String>[];
    void walk(RenderObject o) {
      if (o is RenderParagraph) {
        final text = o.text.toPlainText();
        if (text.trim().length > 1 && o.softWrap && o.getMinIntrinsicWidth(double.infinity) > o.size.width + .5) {
          out.add('katkeaa: $text');
        }
        if (o.didExceedMaxLines) out.add('jää yli: $text');
      }
      o.visitChildren(walk);
    }

    walk(tester.renderObject(find.byType(MaterialApp)));
    return out;
  }

  Future<void> show(WidgetTester tester, Widget page) async {
    for (final width in [360.0, 384.0]) {
      tester.view.physicalSize = Size(width, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(width),
          theme: ThemeData(fontFamily: 'Roboto'),
          builder: (c, w) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(2)),
            child: w!,
          ),
          home: page,
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(broken(tester), isEmpty, reason: '$width');
    }
    await tester.pumpWidget(const SizedBox());
  }

  Workout gym() => Workout(date: day, title: 'Koko keho A')
    ..minutes = 53
    ..feeling = 4
    ..exercises.addAll([
      ExerciseEntry('Penkkipunnerrus', [SetEntry(162.5, 10), SetEntry(165, 6, pr: true)]),
      ExerciseEntry('Bulgarialainen askelkyykky', [SetEntry(15, 12)]),
    ]);

  testWidgets('Treeni valmis', (tester) => show(tester, SavedScreen(workout: gym(), fresh: true)));
  testWidgets('Aiempi treeni', (tester) => show(tester, SavedScreen(workout: gym(), history: true)));
  testWidgets('Aiempi liikunta', (tester) async {
    final w = Workout(date: day, title: 'Juoksu', activity: 'Juoksu')
      ..started = day.add(const Duration(hours: 8))
      ..seconds = 3996
      ..minutes = 67
      ..distanceKm = 12
      ..hrAvg = 140
      ..feeling = 3;
    store.workouts = [w];
    await show(tester, ActivityScreen(workout: w));
  });

  testWidgets('Kellotaulun numerot eivät mene päällekkäin', (tester) async {
    for (final (scale, expected) in [(1.0, 1.0), (1.3, 1.3), (2.0, 1.3)]) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(scale),
          builder: (c, w) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
            child: w!,
          ),
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => pickTime(c, const TimeOfDay(hour: 8, minute: 30), title: 'Loppui'),
              child: const Text('Avaa'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Avaa'));
      await tester.pumpAndSettle();
      final scaler = MediaQuery.textScalerOf(tester.element(find.byType(TimePickerDialog)));
      expect(scaler.scale(16), closeTo(16 * expected, .01), reason: '$scale');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
