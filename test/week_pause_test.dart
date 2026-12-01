import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/models.dart' show dateOnly;
import 'package:treenipaivakirja/ui/home.dart' show MonthCalendar;

// Tauko näkyy viikko- ja kuukausinäkymässä korostusnauhana syyn värillä ja ensimmäisen päivän alla syyn kuvake
// (käyttäjä 29.11. ja 30.11., luonnos B). Keksityt tauot.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => settings.pauses = []);

  Future<void> show(WidgetTester tester, bool week) async {
    final today = dateOnly(DateTime.now());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MonthCalendar(month: DateTime(today.year, today.month), onShift: (_) {}, week: week, home: true),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  for (final week in [true, false]) {
    for (final (reason, name, emoji) in [
      ('loma', 'Loma', '🏖'),
      ('sairas', 'Sairastauko', '🤒'),
      ('vamma', 'Vammatauko', '🩹'),
    ]) {
      testWidgets('$reason ${week ? 'viikko' : 'kuukausi'}näkymässä', (tester) async {
        final today = dateOnly(DateTime.now());
        settings.pauses = [Pause(today, reason, today)];
        await show(tester, week);
        expect(find.bySemanticsLabel(RegExp(name)), findsWidgets);
        expect(find.text(emoji), findsOneWidget);
      });
    }
  }

  testWidgets('Monipäiväinen tauko: yksi kuvake ensimmäisen päivän alla, nauha jatkuu', (tester) async {
    final today = dateOnly(DateTime.now());
    final monday = today.subtract(Duration(days: today.weekday - 1));
    settings.pauses = [Pause(monday, 'sairas', monday.add(const Duration(days: 2)))];
    await show(tester, true);
    expect(find.bySemanticsLabel(RegExp('Sairastauko')), findsNWidgets(3));
    expect(find.text('🤒'), findsOneWidget);
    // Kolme nauhan palaa: vain ensimmäisessä pyöreä vasen pää, vain viimeisessä pyöreä oikea pää.
    final bands = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .map((b) => b.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.color != null && d.borderRadius is BorderRadius && d.color!.a < .5)
        .map((d) => d.borderRadius! as BorderRadius)
        .toList();
    expect(bands, hasLength(3));
    expect(bands.where((r) => r.topLeft != Radius.zero), hasLength(1));
    expect(bands.where((r) => r.topRight != Radius.zero), hasLength(1));
  });

  testWidgets('Avoin tauko näkyy vain tähän päivään asti, päättymispäivällinen myös tulevina', (tester) async {
    final today = dateOnly(DateTime.now());
    final monday = today.subtract(Duration(days: today.weekday - 1));
    settings.pauses = [Pause(monday, 'sairas')];
    await show(tester, true);
    expect(find.bySemanticsLabel(RegExp('Sairastauko')), findsNWidgets(today.weekday));
    settings.pauses = [Pause(monday, 'loma', monday.add(const Duration(days: 6)))];
    await show(tester, true);
    expect(find.bySemanticsLabel(RegExp('Loma')), findsNWidgets(7));
  });

  testWidgets('Kuukauden selite näyttää taukojen syyt nauhan väreillä, ei sinistä "Tauko"', (tester) async {
    // Yötesti 1.12. [Nothing]: selitteessä oli yhä sininen "Tauko", vaikka nauhat ovat syyn värisiä.
    settings.pauses = [
      Pause(DateTime(2020, 1, 6), 'vamma', DateTime(2020, 1, 8)),
      Pause(DateTime(2020, 2, 3), 'sairas', DateTime(2020, 2, 4)),
      Pause(DateTime(2020, 3, 2), 'sairas', DateTime(2020, 3, 3)),
    ];
    await show(tester, false);
    expect(find.text('Tauko'), findsNothing);
    expect(find.text('Sairastauko'), findsOneWidget);
    expect(find.text('Vammatauko'), findsOneWidget);
    expect(find.text('Loma'), findsNothing);
    final dots = tester
        .widgetList<Container>(find.byType(Container))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.shape == BoxShape.circle && d.color != null)
        .map((d) => d.color!.toARGB32())
        .toSet();
    expect(dots, contains(const Color(0xFFF28B82).withValues(alpha: .42).toARGB32()));
    expect(dots, contains(const Color(0xFFB39DDB).withValues(alpha: .42).toARGB32()));
  });
}
