import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/home_extras.dart';
import 'package:treenipaivakirja/insights.dart' show weekStart;
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/program.dart';
import 'package:treenipaivakirja/program_edit.dart' show suggestDay;
import 'package:treenipaivakirja/ui/landscape.dart';
import 'package:treenipaivakirja/ui/home_extras_ui.dart';
import 'package:treenipaivakirja/ui/new_workout.dart' show IgnoreWhileOpening;
import 'package:treenipaivakirja/ui/start_panels.dart' show PeriodCard, showGymPanel;
import 'package:treenipaivakirja/ui/workout.dart' show WorkoutScreen;

// Etusivun lisäkortit (17.11.): viikkoputki, seuraava ohjelman päivä ja yön alin syke. Keksityt tiedot.
void main() {
  // Rivikortit avattuina: testit katsovat niiden sisältöä.
  setUp(() => HomeRowCard.open.addAll(['streak', 'recovery']));
  tearDown(HomeRowCard.open.clear);
  final today = DateTime(2026, 11, 18); // keskiviikko
  final thisMon = weekStart(today);

  Workout gym(DateTime d) =>
      Workout(date: d, title: 'Treeni')..exercises.add(ExerciseEntry('Takakyykky', [SetEntry(80, 5)]));
  Workout run(DateTime d, int min) => Workout(date: d, title: 'Juoksu', activity: 'Juoksu')
    ..distanceKm = min / 6
    ..seconds = min * 60;
  // Viikko, jolla molemmat suositukset: 2 salipäivää + 3 × 60 min juoksua.
  List<Workout> fullWeek(DateTime mon) => [
    gym(mon),
    gym(addDays(mon, 2)),
    run(addDays(mon, 1), 60),
    run(addDays(mon, 3), 60),
    run(addDays(mon, 5), 60),
  ];

  test('yötesti 18.11.: pelkät tulevat treenit eivät kaada viikkoputkea', () {
    final s = whoStreak([gym(addDays(thisMon, 14))], today);
    expect(s.weeks, isNotEmpty);
    expect(s.weeks.last.$1, thisMon);
    expect(s.current, 0);
  });

  test('viikkoputki: täydet viikot, katkos, kuluva viikko kesken ei katkaise', () {
    final ws = [
      ...fullWeek(addDays(thisMon, -42)),
      // -35: vain sali (yksi suositus) katkaisee
      gym(addDays(thisMon, -35)),
      gym(addDays(thisMon, -33)),
      ...fullWeek(addDays(thisMon, -28)),
      ...fullWeek(addDays(thisMon, -21)),
      ...fullWeek(addDays(thisMon, -14)),
      ...fullWeek(addDays(thisMon, -7)),
      gym(thisMon),
    ];
    final s = whoStreak(ws, today);
    expect(s.current, 4);
    expect(s.best, 4);
    expect(s.weeks.last, (thisMon, WeekMark.open));
    expect(s.weeks.map((w) => w.$2), [
      WeekMark.both,
      WeekMark.one,
      WeekMark.both,
      WeekMark.both,
      WeekMark.both,
      WeekMark.both,
      WeekMark.open,
    ]);
    // Kuluva viikko täyttyy: lasketaan mukaan.
    expect(whoStreak([...ws, ...fullWeek(thisMon)], today).current, 5);
  });

  test('viikkoputki: tyhjä viikko katkaisee, taukoviikko ei', () {
    final ws = [...fullWeek(addDays(thisMon, -21)), ...fullWeek(addDays(thisMon, -7))];
    expect(whoStreak(ws, today).current, 1);
    expect(whoStreak(ws, today).best, 1);
    final pause = Pause(addDays(thisMon, -14), 'sairas', addDays(thisMon, -9));
    final s = whoStreak(ws, today, pauses: [pause]);
    expect(s.current, 2);
    expect(s.weeks[1].$2, WeekMark.pause);
    expect(whoStreak(const [], today).current, 0);
  });

  test('yön alin syke: viimeisin, 3 yön keskiarvo ja mediaani 28 yöstä', () {
    final nights = <DateTime, int>{
      for (var i = 3; i < 20; i++) addDays(today, -i): 50 + i % 3, // 50–52, mediaani 51
      addDays(today, -2): 56,
      addDays(today, -1): 57,
      today: 58,
    };
    final n = nightHr(nights, today)!;
    expect(n.last, 58);
    expect(n.recent, 57);
    expect(n.base, 51);
    expect(n.delta, 6);
    // Liian vähän öitä vertailuun.
    expect(nightHr({today: 50, addDays(today, -1): 52}, today)!.base, isNull);
    // Viimeisin yö yli 3 päivää sitten: ei näytetä.
    expect(nightHr({addDays(today, -5): 50}, today), isNull);
    expect(nightHr(const {}, today), isNull);
  });

  testWidgets('kortit: putki, seuraava päivä ohjelmasta ja korkea yösyke', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final now = dateOnly(DateTime.now());
    final mon = weekStart(now);
    store.workouts = [...fullWeek(addDays(mon, -14)), ...fullWeek(addDays(mon, -7))];
    settings.program = generateProgram(goal: 'kunto', experience: 'keski', days: 3, minutes: 60, injuries: const []);
    // Terveys ja hyvinvointi käytössä: WHO-putki (pelkässä treenipäiväkirjassa treeniputki, testi alla).
    settings.bodyTracker = true;
    addTearDown(() => settings.bodyTracker = false);
    NightHrData.debugNights = {
      for (var i = 3; i < 20; i++) addDays(now, -i): 50,
      addDays(now, -2): 57,
      addDays(now, -1): 57,
      now: 57,
    };
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: Column(children: [StreakCard(), NextDayCard(), NightHrCard()])),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('streakCard')), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.byKey(const ValueKey('nextDayCard')), findsOneWidget);
    expect(find.text(settings.program!.plan.first.uiName), findsOneWidget);
    expect(find.byKey(const ValueKey('nightHrCard')), findsOneWidget);
    // Uusi ulkoasu (18.11.): yösyke ruutuna punaisella reunalla ja ⚠; napautus avaa neuvon.
    expect(find.byKey(const ValueKey('nightTile_nighthr')), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('nightTile_nighthr')));
    await tester.pumpAndSettle();
    expect(find.text('Yösyke selvästi koholla'), findsOneWidget);
    expect(find.textContaining('Mishra 2020'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    // Ei omaa ?-painiketta kortissa (ohje etusivun ?-ohjeessa, 18.11.).
    expect(find.byKey(const ValueKey('recoveryHelp')), findsNothing);
    // Yösyke valittavissa kuten muutkin ruudut (18.11.): pois valittuna ruutu ja kortti katoavat.
    settings.setNightTile('nighthr', false);
    await tester.pump();
    expect(find.byKey(const ValueKey('nightTile_nighthr')), findsNothing);
    settings.setNightTile('nighthr', true);
    await tester.pump();
    settings.program = null;
    NightHrData.debugNights = const {};
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Column(children: [NextDayCard(), NightHrCard()])),
      ),
    );
    expect(find.byKey(const ValueKey('nextDayCard')), findsNothing);
    expect(find.byKey(const ValueKey('nightHrCard')), findsNothing);
  });

  testWidgets('Seuraava treeni: Aloita aloittaa ehdotetun päivän suoraan; tupla-napautus avaa yhden (5.12.)', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    store.workouts = [];
    settings.program = generateProgram(goal: 'kunto', experience: 'keski', days: 3, minutes: 60, injuries: const []);
    addTearDown(() => settings.program = null);
    final eq = [...settings.equipment];
    settings.equipment.clear(); // ei lämmittelykysymystä: treeni avautuu heti
    addTearDown(() => settings.equipment.addAll(eq));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: NextDayCard())),
      ),
    );
    final day = settings.program!.plan.first;
    await tester.tap(find.byKey(const ValueKey('nextDayStart')));
    await tester.tap(find.byKey(const ValueKey('nextDayStart')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutScreen), findsOneWidget);
    expect(tester.widget<WorkoutScreen>(find.byType(WorkoutScreen)).workout.programDay, day.name);
    // Ei salipaneelia välissä.
    expect(find.byKey(const ValueKey('panelStartSuggested')), findsNothing);
  });

  testWidgets('Seuraava treeni: treenin ollessa käynnissä ei Aloita-painiketta (yötesti 6.12.)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime.now();
    settings.program = generateProgram(goal: 'kunto', experience: 'keski', days: 3, minutes: 60, injuries: const []);
    addTearDown(() => settings.program = null);
    // Keksitty käynnissä oleva salitreeni: yksi sarja, aloitettu minuutti sitten.
    final started = now.subtract(const Duration(minutes: 1));
    store.workouts = [
      Workout(date: DateTime(started.year, started.month, started.day), title: 'Koko keho A')
        ..started = started
        ..exercises.add(ExerciseEntry('Takakyykky', [SetEntry(60, 5)])),
    ];
    addTearDown(() => store.workouts = []);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: NextDayCard())),
      ),
    );
    expect(find.byKey(const ValueKey('nextDayCard')), findsOneWidget);
    expect(find.byKey(const ValueKey('nextDayStart')), findsNothing);
    // Valmis treeni: Aloita palaa.
    store.workouts.first.minutes = 30;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: NextDayCard(key: UniqueKey())),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('nextDayStart')), findsOneWidget);
  });

  testWidgets('Salipaneelin ALOITA UUSI aloittaa uuden treenin, ei avaa valittua päivää keskeneräisen päälle (6.12.)', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    settings.program = generateProgram(goal: 'kunto', experience: 'keski', days: 3, minutes: 60, injuries: const []);
    addTearDown(() => settings.program = null);
    final eq = [...settings.equipment];
    settings.equipment.clear();
    addTearDown(() => settings.equipment.addAll(eq));
    final now = DateTime.now();
    final started = now.subtract(const Duration(minutes: 1));
    final first = settings.program!.plan.first;
    Widget app() => MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(onPressed: () => showGymPanel(context), child: const Text('paneeli')),
        ),
      ),
    );
    // Käynnissä oleva (aloitettu minuutti sitten): vain Jatka, ei uuden aloitusta, kuten etusivulla (käyttäjä 6.12.).
    final running = Workout(date: DateTime(now.year, now.month, now.day), title: first.display, programDay: first.name)
      ..started = started
      ..exercises.add(ExerciseEntry('Takakyykky', [SetEntry(60, 5)]));
    store.workouts = [running];
    addTearDown(() => store.workouts = []);
    await tester.pumpWidget(app());
    await tester.tap(find.text('paneeli'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Jatka'), findsOneWidget);
    expect(find.text('ALOITA UUSI'), findsNothing);
    expect(find.byKey(const ValueKey('panelStartSuggested')), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    // Hylätty keskeneräinen (ei käynnissä, tässä ilman aloitusaikaa): ALOITA UUSI aloittaa uuden treenin.
    final open = Workout(date: DateTime(now.year, now.month, now.day), title: first.display, programDay: first.name)
      ..exercises.add(ExerciseEntry('Takakyykky', [SetEntry(60, 5)]));
    store.workouts = [open];
    await tester.pumpWidget(app());
    await tester.tap(find.text('paneeli'));
    await tester.pumpAndSettle();
    expect(find.text('ALOITA UUSI'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('panelStartSuggested')));
    await tester.pumpAndSettle();
    final w = tester.widget<WorkoutScreen>(find.byType(WorkoutScreen)).workout;
    expect(identical(w, open), isFalse);
    expect(w.session, 2);
    expect(w.title, isNot(open.title));
    expect(w.exercises, isEmpty);
    expect(open.exercises.single.sets, hasLength(1));
    // Ilmoituksen ajastin pysähtyy, kun keskeneräistä treeniä ei enää ole.
    store.workouts = [];
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('Salipaneeli puolenyön jälkeen: eilen alkanut käynnissä oleva treeni saa Jatka-rivin (yötesti 7.12.)', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    settings.program = generateProgram(goal: 'kunto', experience: 'keski', days: 3, minutes: 60, injuries: const []);
    addTearDown(() => settings.program = null);
    final first = settings.program!.plan.first;
    final now = DateTime(2026, 12, 8, 0, 30);
    final late = Workout(date: DateTime(2026, 12, 7), title: first.display, programDay: first.name)
      ..started = DateTime(2026, 12, 7, 23, 10)
      ..exercises.add(ExerciseEntry('Takakyykky', [SetEntry(60, 5)]));
    store.workouts = [late];
    addTearDown(() => store.workouts = []);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showGymPanel(context, now: now),
              child: const Text('paneeli'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('paneeli'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Jatka'), findsOneWidget);
    expect(find.text('ALOITA'), findsNothing);
    expect(find.byKey(const ValueKey('panelStartSuggested')), findsNothing);
    await tester.tap(find.textContaining('Jatka'));
    await tester.pumpAndSettle();
    expect(tester.widget<WorkoutScreen>(find.byType(WorkoutScreen)).workout.started, late.started);
    store.workouts = [];
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('Seuraava treeni: käynnissä olevaa päivää (myös pelkkä lämmittely) ei ehdoteta (6.12.)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime.now();
    settings.program = generateProgram(goal: 'kunto', experience: 'keski', days: 3, minutes: 60, injuries: const []);
    addTearDown(() => settings.program = null);
    store.workouts = [];
    addTearDown(() => store.workouts = []);
    final first = suggestDay(settings.program!, store.workouts, now).$1;
    final plan = settings.program!.plan;
    final next = plan[(plan.indexOf(first) + 1) % plan.length];
    // Keksitty käynnissä oleva lämmittely ehdotetulle päivälle (ei sarjoja).
    final started = now.subtract(const Duration(minutes: 1));
    store.workouts = [
      Workout(date: DateTime(started.year, started.month, started.day), title: first.display, programDay: first.name)
        ..started = started
        ..warmup = Warmup('Crosstrainer', 10),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: NextDayCard())),
      ),
    );
    expect(find.text(next.uiName), findsOneWidget);
    expect(find.text(first.uiName), findsNothing);
  });

  testWidgets('Lämmittelypaneeli ei ota napautuksia avautumisen aikana (tupla-napautus, yötesti 6.12.)', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    settings.program = generateProgram(goal: 'kunto', experience: 'keski', days: 3, minutes: 60, injuries: const []);
    addTearDown(() => settings.program = null);
    store.workouts = [];
    expect(settings.equipment.length, greaterThan(1));
    NextDayCard.debugResetTapGuard();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: NextDayCard())),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('nextDayStart')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // Avautumassa: toinen napautus ei valitse laitetta.
    await tester.tap(find.byKey(const ValueKey('warmupEq1')), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 250)); // avautumisanimaatio valmis
    expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('warmupEq1'))).selected, isFalse);
    // Heti avautumisen jälkeen (tupla-napautuksen toinen napautus, yötesti 7.12. OnePlus): ei vielä valintaa.
    await tester.tap(find.byKey(const ValueKey('warmupEq1')), warnIfMissed: false);
    await tester.pump();
    expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('warmupEq1'))).selected, isFalse);
    await tester.pump(const Duration(milliseconds: 400));
    // Avattuna napautus toimii.
    await tester.tap(find.byKey(const ValueKey('warmupEq1')));
    await tester.pump();
    expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('warmupEq1'))).selected, isTrue);
  });

  testWidgets('Napautussuoja odottaa myös, kun paneeli on jo auki rakennettaessa (animaatiot pois, yötesti 8.12.)', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: IgnoreWhileOpening(
          child: Center(
            child: TextButton(onPressed: () => taps++, child: const Text('siru')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('siru'), warnIfMissed: false);
    await tester.pump();
    expect(taps, 0);
    await tester.pump(IgnoreWhileOpening.settle);
    await tester.tap(find.text('siru'));
    await tester.pump();
    expect(taps, 1);
  });

  test('treeniputki (19.11.): ohjelman päivät viikossa, vajaa viikko katkaisee, kuluva kesken ei', () {
    final ws = [
      for (final w in [-3, -2, -1]) ...[
        gym(addDays(thisMon, 7 * w)),
        gym(addDays(thisMon, 7 * w + 2)),
        gym(addDays(thisMon, 7 * w + 4)),
      ],
      gym(thisMon),
    ];
    final s = trainingStreak(ws, today, 3);
    expect((s.current, s.best), (3, 3));
    expect(s.weeks.last.$2, WeekMark.open);
    // Juoksut eivät kerrytä salitreenaajan putkea, mutta kerryttävät molempien.
    final runs = [
      for (final d in [0, 2, 4]) run(addDays(thisMon, -7 + d), 30),
    ];
    expect(trainingStreak(runs, today, 3).current, 0);
    expect(trainingStreak(runs, today, 3, mode: 'both').current, 1);
    // Vajaa viikko (2/3) katkaisee.
    final short = [
      gym(addDays(thisMon, -14)),
      gym(addDays(thisMon, -12)),
      gym(addDays(thisMon, -10)),
      gym(addDays(thisMon, -7)),
    ];
    final s2 = trainingStreak(short, today, 3);
    expect((s2.current, s2.best), (0, 1));
    expect(s2.weeks[s2.weeks.length - 2].$2, WeekMark.one);
  });

  testWidgets('pelkkä treenipäiväkirja: Treeniputki-kortti ohjelman tavoitteella', (tester) async {
    SharedPreferences.setMockInitialValues({});
    settings
      ..bodyTracker = false
      ..dailySteps = false
      ..trainMode = 'gym';
    final now = dateOnly(DateTime.now());
    final mon = weekStart(now);
    settings.program = generateProgram(
      goal: 'lihaskasvu',
      experience: 'keski',
      days: 3,
      minutes: 60,
      injuries: const [],
    );
    store.workouts = [
      for (final w in [-2, -1])
        for (final d in [0, 2, 4]) gym(addDays(mon, 7 * w + d)),
    ];
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: StreakCard())),
      ),
    );
    expect(find.text('Treeniputki'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.textContaining('treenitavoitteessa (3 treeniä)'), findsOneWidget);
    expect(find.textContaining('WHO'), findsNothing);
  });

  testWidgets('pelkkä treenipäiväkirja: treeniaika lasketaan sekunneista yhteen (yötesti 20.11.)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    settings
      ..bodyTracker = false
      ..dailySteps = false
      ..trainMode = 'gym'
      ..program = null;
    final mon = weekStart(dateOnly(DateTime.now()));
    // 51 s + 2 min 30 s = 3 min 21 s: ennen jokainen treeni katkaistiin minuuteiksi erikseen (0 + 2 = 0:02).
    store.workouts = [gym(mon)..seconds = 51, gym(addDays(mon, 1))..seconds = 150];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PeriodCard(
              monthView: false,
              month: DateTime(mon.year, mon.month),
              weekOf: mon,
              onMode: (_) {},
              onShift: (_) {},
              calendar: const SizedBox(),
            ),
          ),
        ),
      ),
    );
    expect(find.text('0:03'), findsOneWidget);
    expect(find.text('0:02'), findsNothing);
  });
}
