import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/daily_steps.dart';
import 'package:treenipaivakirja/l10n.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/program.dart';
import 'package:treenipaivakirja/theme.dart';
import 'package:treenipaivakirja/ui/home_extras_ui.dart';
import 'package:treenipaivakirja/ui/landscape.dart';
import 'package:treenipaivakirja/ui/shell.dart';
import 'package:treenipaivakirja/ui/body_screen.dart';
import 'package:treenipaivakirja/ui/bug_report.dart';
import 'package:treenipaivakirja/ui/drawer.dart';
import 'package:treenipaivakirja/ui/hr_ui.dart';
import 'package:treenipaivakirja/ui/import_export.dart';
import 'package:treenipaivakirja/ui/injury_screen.dart';
import 'package:treenipaivakirja/ui/intro.dart';
import 'package:treenipaivakirja/ui/maxes_editor.dart';
import 'package:treenipaivakirja/ui/new_workout.dart';
import 'package:treenipaivakirja/ui/onboarding.dart';
import 'package:treenipaivakirja/ui/picker.dart';
import 'package:treenipaivakirja/ui/program_screen.dart';
import 'package:treenipaivakirja/ui/programs_screen.dart';
import 'package:treenipaivakirja/ui/running_screen.dart';
import 'package:treenipaivakirja/ui/set_logger.dart';
import 'package:treenipaivakirja/ui/stats_screen.dart';
import 'package:treenipaivakirja/ui/workout.dart';
import 'package:treenipaivakirja/ui/steps_ui.dart';
import 'package:treenipaivakirja/ui/exercise_guide.dart';
import 'package:treenipaivakirja/ui/home.dart';
import 'package:treenipaivakirja/ui/home_settings.dart';
import 'package:treenipaivakirja/ui/licenses_screen.dart';
import 'package:treenipaivakirja/ui/run_bands.dart';
import 'package:treenipaivakirja/ui/start_panels.dart';
import 'package:treenipaivakirja/ui/widgets.dart';
import 'package:treenipaivakirja/ui/activity.dart';
import 'package:treenipaivakirja/ui/finish_sheet.dart';
import 'package:treenipaivakirja/ui/battery_ui.dart';
import 'package:treenipaivakirja/ui/dumbbell_review.dart';
import 'package:treenipaivakirja/ui/health_bulk_ui.dart';
import 'package:treenipaivakirja/ui/health_import.dart';
import 'package:treenipaivakirja/ui/health_sheet.dart';
import 'package:treenipaivakirja/ui/maps_screen.dart';
import 'package:treenipaivakirja/ui/move_select.dart';
import 'package:treenipaivakirja/ui/percent_sheet.dart';
import 'package:treenipaivakirja/ui/places_screen.dart';
import 'package:treenipaivakirja/ui/record_screen.dart';
import 'package:treenipaivakirja/ui/share_card.dart';
import 'package:treenipaivakirja/ui/whats_new_dialog.dart';
import 'package:treenipaivakirja/whats_new.dart';
import 'package:treenipaivakirja/ui/plate_sheet.dart';

// Etusivun kuvat uuden ilmeen tarkistukseen (ei kuulu tavalliseen ajoon): GIEVRA_SHOTS=<kansio> flutter test
// test/shots/home_shots_test.dart. Keksityt treenit.
final _out = Platform.environment['GIEVRA_SHOTS'];

void _data() {
  final today = dateOnly(DateTime.now());
  Workout gym(int d) => Workout(date: addDays(today, -d), title: 'Koko keho A')
    ..minutes = 50
    ..exercises.add(ExerciseEntry('Takakyykky', [SetEntry(80, 5), SetEntry(80, 5)]));
  Workout run(int d) => Workout(date: addDays(today, -d), title: 'Juoksu', activity: 'Juoksu')
    ..distanceKm = 6.5
    ..seconds = 2278;
  store.workouts = [
    run(1),
    gym(2),
    for (var i = 0; i < 6; i++) ...[gym(4 + i * 4), run(5 + i * 4), gym(5 + i * 4)],
  ];
  settings
    ..started = true
    ..introDone = true
    ..trainMode = 'both'
    ..bodyTracker = true
    ..dailySteps = true
    ..homeHidden = {'sleep', 'night'}
    ..program = generateProgram(goal: 'lihaskasvu', experience: 'keski', days: 3, minutes: 60, injuries: const []);
  debugStepsSupported = true;
  final steps = {for (var i = 0; i < 25; i++) addDays(today, -i): 3500 + (i * 2700) % 9000};
  dailySteps.debugSource = (_, _) async => {
    for (final e in steps.entries) e.key: (e.value, <String>['Oura']),
  };
  dailySteps.days.addAll(steps);
  NightHrData.debugNights = {for (var i = 0; i < 20; i++) addDays(today, -i): 50 + i % 3};
}

void main() {
  setUpAll(() async {
    if (_out == null) return;
    Directory(_out!).createSync(recursive: true);
    final tmp = Directory.systemTemp.createTempSync('gievra-shots').path;
    // Laitteen kanavat puuttuvat testistä: lupa myönnetty ja keksitty versiotieto.
    for (final (name, reply) in [
      ('flutter.baseflow.com/permissions/methods', 1),
      (
        'dev.fluttercommunity.plus/package_info',
        {'appName': 'Gievra', 'packageName': 'fi.somby.gievra', 'version': '1.0', 'buildNumber': '1'},
      ),
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(name),
        (_) async => reply,
      );
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => tmp,
    );
    final root =
        '${Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/sdk/flutter'}'
        '/bin/cache/artifacts/material_fonts';
    Future<void> font(String family, List<String> files) async {
      final l = FontLoader(family);
      for (final f in files) {
        l.addFont(Future.value(File(f.startsWith('/') ? f : '$root/$f').readAsBytesSync().buffer.asByteData()));
      }
      await l.load();
    }

    await font('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']);
    await font('MaterialIcons', ['MaterialIcons-Regular.otf']);
    await font('Emoji', ['/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf']);
  });

  for (final (name, b, scale, size, lang, open, month) in [
    ('vaalea', Brightness.light, 1.0, const Size(390, 1250), 'fi', false, false),
    ('tumma', Brightness.dark, 1.0, const Size(390, 1250), 'fi', false, false),
    ('auki', Brightness.light, 1.0, const Size(390, 1500), 'fi', true, true),
    ('iso', Brightness.light, 2.0, const Size(360, 1700), 'se', false, false),
    ('vaaka', Brightness.light, 1.0, const Size(850, 390), 'en', false, false),
  ]) {
    testWidgets('etusivu: $name', skip: _out == null, (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      tester.view.padding = const FakeViewPadding(top: 56);
      addTearDown(tester.view.reset);
      debugSetCatalog(lang, lang == 'fi' ? const {} : parsePo(File('assets/l10n/$lang.po').readAsStringSync()));
      _data();
      HomeRowCard.open.clear();
      if (open) HomeRowCard.open.addAll(['streak', 'recovery']);
      final key = GlobalKey();
      final base = buildTheme(b);
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: base.copyWith(textTheme: base.textTheme.apply(fontFamilyFallback: const ['Emoji'])),
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: const MainShell(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      if (month) {
        await tester.tap(find.byKey(const ValueKey('periodMonth')));
        await tester.pump(const Duration(milliseconds: 500));
      }
      await tester.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      debugStepsSupported = null;
      debugSetCatalog('fi', const {});
    });
  }

  // Muut näkymät: jokainen vaaleana ja tummana, saameksi suurella tekstillä, vaakana ja kapealla näytöllä.
  Workout live() => Workout(date: dateOnly(DateTime.now()), title: 'Koko keho A')
    ..exercises.addAll([
      ExerciseEntry('Takakyykky', [SetEntry(80, 5, rir: 2), SetEntry(80, 5, rir: 1)]),
      ExerciseEntry('Penkkipunnerrus', []),
    ]);
  final screens = <String, Widget Function()>{
    'ohjelma': () => const ProgramScreen(),
    'tilastot': () => const StatsScreen(),
    'kalenteri': () => const StatsScreen(tab: 'calendar'),
    'tyhja': () => WorkoutScreen(
      workout: Workout(date: dateOnly(DateTime.now()), title: 'Vapaa treeni'),
    ),
    'lisaa': () => const MoreScreen(),
    'asetukset': () => const SettingsScreen(),
    'tietoa': () => const AboutScreen(),
    'sarja': () => SetLoggerScreen(
      date: dateOnly(DateTime.now()),
      entry: live().exercises.first,
      onChanged: () async {},
      target: Target(3, 5, 8, '1–2', 120, ''),
    ),
    'treeni': () => WorkoutScreen(workout: live()),
    'valmis': () => SavedScreen(workout: store.workouts.first, history: true),
    'uusi': () => NewWorkoutScreen(date: dateOnly(DateTime.now())),
    'liike': () => const ExercisePickerScreen(),
    'vamma': () => const InjuryScreen(initial: []),
    'tuonti': () => const ImportExportScreen(),
    'paino': () => const BodyScreen(),
    'ohjelmat': () => const ProgramsScreen(),
    'ennatykset': () => const MaxesScreen(),
    'juoksu': () => const RunningScreen(),
    'ongelma': () => const BugReportScreen(),
    'aloitus': () => const OnboardingScreen(),
    'ohjattu': () => const IntroScreen(),
    'sykevyo': () => const HrScreen(),
    'lisenssit': () => const LicensesScreen(version: '1.0'),
    'askeleet': () => const StatsScreen(tab: 'steps'),
    'uni': () => const StatsScreen(tab: 'sleep'),
    'kehitys': () => const StatsScreen(tab: 'progress'),
    'ennatystilasto': () => const StatsScreen(tab: 'records'),
    'kartat': () => const MapsScreen(),
    'paikat': () => const PlacesScreen(),
    'gps': () => const RecordScreen(sport: 'Juoksu'),
    'liikevalinta': () => const MoveSelectScreen(),
    'hc_tuonti': () => const HealthImportScreen(),
    'hc_vanhat': () => const HealthBulkImportScreen(),
    'kasipainot': () => const DumbbellReviewScreen(),
    'jaa_kuva': () => ShareCardScreen(card: WorkoutShareCard(store.workouts.first), fileName: 'treeni'),
  };
  // Ikkunat, paneelit ja valikot: avataan näkymän päälle (30.12.: jokainen sivu ja ikkuna katsotaan läpi).
  final windows = <String, void Function(BuildContext)>{
    for (final g in SettingsGroup.values) 'asetus_${g.name}': (c) => openSettingsGroup(c, g),
    'paiva': (c) => showDay(c, dateOnly(DateTime.now())),
    'valikko': (c) => showMenu<String>(
      context: c,
      position: const RelativeRect.fromLTRB(200, 90, 12, 0),
      items: [
        menuRow(c, 'share', Icons.share_outlined, t('Jaa')),
        menuRow(c, 'rename', Icons.edit_outlined, t('Nimeä treeni')),
        menuRow(c, 'delete', Icons.delete_outline, t('Poista treeni'), danger: true),
      ],
    ),
    'tietoikkuna': showAbout,
    'palaute': showFeedback,
    'tuki': showSupport,
    'tauko': showPauseDialog,
    'ohje': showHomeHelp,
    'liikeohje': (c) => showExerciseGuide(c, 'Takakyykky'),
    'liikuntapaneeli': showActivityPanel,
    'salipaneeli': showGymPanel,
    'lammittely': (c) => askWarmupAndStart(c, date: dateOnly(DateTime.now())),
    'sykealueet': showZoneInfo,
    'tavoite': (c) => editGoal(c, null),
    'askeltavoite': (c) => editStepsGoal(c, 8000),
    'sykeprofiili': askHrProfile,
    'vauhtialueet': editRunBands,
    'luku': (c) => askNumber(c, t('Oma maksimisyke (0 = arvio iästä)'), 185, decimals: false),
    'paivays': (c) => pickDate(c, initial: DateTime.now(), first: DateTime(2020), last: DateTime(2030)),
    'prosentit': (c) => showPercentSheet(c, exercise: 'Takakyykky', date: DateTime.now()),
    'levyt': (c) => showPlateSheet(c, kg: 80),
    'lopetus': showFinishSheet,
    'liikunta': (c) => Navigator.of(c).push(
      MaterialPageRoute<void>(
        builder: (_) => ActivityScreen(
          workout: Workout(date: dateOnly(DateTime.now()), title: 'Juoksu')..activity = 'Juoksu',
          manual: true,
        ),
      ),
    ),
    'kello': (c) => pickTime(c, const TimeOfDay(hour: 8, minute: 30), title: t('Aloitus')),
    'tuntuma': askFeeling,
    'akku': showBatteryHelp,
    'uutta': (c) => showWhatsNew(c, whatsNew.take(4).toList(), '1.0'),
    'askelpaiva': (c) => showStepsDay(c, dateOnly(DateTime.now())),
    'terveystiedot': (c) => showHealthSheet(c, store.workouts.first),
    'raskaus': (c) => showHeavySheet(c, store.workouts.first, 3),
    'viesti': (c) => ScaffoldMessenger.of(c).showSnackBar(
      SnackBar(
        content: Text(t('Varmuuskopio tallennettu.')),
        action: SnackBarAction(label: t('Kumoa'), onPressed: () {}),
      ),
    ),
  };
  for (final (mode, b, scale, size, lang) in [
    ('vaalea', Brightness.light, 1.0, const Size(390, 844), 'fi'),
    ('tumma', Brightness.dark, 1.0, const Size(390, 844), 'en'),
    ('iso', Brightness.light, 2.0, const Size(360, 760), 'se'),
    ('vaaka', Brightness.dark, 1.0, const Size(850, 390), 'fi'),
  ]) {
    for (final (name, make, open) in [
      for (final e in screens.entries) (e.key, e.value, null as void Function(BuildContext)?),
      for (final e in windows.entries) ('w_${e.key}', () => const ProgramScreen() as Widget, e.value),
    ]) {
      if (open != null && mode == 'vaaka') continue;
      testWidgets('näkymä $name: $mode', skip: _out == null, (tester) async {
        SharedPreferences.setMockInitialValues({});
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        tester.view.physicalSize = size * 2;
        tester.view.devicePixelRatio = 2;
        tester.view.padding = const FakeViewPadding(top: 56, bottom: 32);
        addTearDown(tester.view.reset);
        debugSetCatalog(lang, lang == 'fi' ? const {} : parsePo(File('assets/l10n/$lang.po').readAsStringSync()));
        _data();
        final key = GlobalKey(), nav = GlobalKey<NavigatorState>();
        final base = buildTheme(b);
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              navigatorKey: nav,
              debugShowCheckedModeBanner: false,
              theme: base.copyWith(
                textTheme: base.textTheme.apply(fontFamilyFallback: const ['Emoji']),
                dialogTheme: base.dialogTheme.copyWith(
                  titleTextStyle: base.dialogTheme.titleTextStyle!.copyWith(fontFamily: 'Roboto'),
                ),
              ),
              builder: (c, child) => MediaQuery(
                data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const SizedBox(),
            ),
          ),
        );
        nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => make()));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        if (open != null) {
          open(tester.element(find.byType(ProgramScreen)));
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 200));
          }
        }
        final error = tester.takeException();
        await tester.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.4);
          final png = await img.toByteData(format: ui.ImageByteFormat.png);
          File('$_out/${mode}_$name.png').writeAsBytesSync(png!.buffer.asUint8List());
        });
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
        debugStepsSupported = null;
        debugDefaultTargetPlatformOverride = null;
        debugSetCatalog('fi', const {});
        expect(error, isNull);
      });
    }
  }
}
