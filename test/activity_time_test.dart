import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/drafts.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/ui/activity.dart';
import 'package:treenipaivakirja/ui/sport_picker.dart';
import 'package:treenipaivakirja/ui/widgets.dart' show fmtClock, pickSport;
import 'package:treenipaivakirja/ui/workout.dart' show SavedScreen;

// Liikunnan lajivalinta (haku, viimeksi, ruudukko) ja ajan kirjaus (Ajanotto / Syötä aika). Keksityt treenit.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store.workouts = [];
  });

  Future<Workout> open(WidgetTester tester, {String? sport}) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final w = Workout(date: DateTime(now.year, now.month, now.day), title: 'Liikunta', activity: sport, session: 9);
    await tester.pumpWidget(MaterialApp(home: ActivityScreen(workout: w)));
    await tester.pump();
    return w;
  }

  testWidgets('Lajivalinta: viimeksi tehdyt, ryhmät kuusi ensin, haku', (tester) async {
    store.workouts = [
      Workout(date: DateTime(2026, 11, 1), title: 'Koripallo', activity: 'Koripallo'),
      Workout(date: DateTime(2026, 11, 3), title: 'Uinti', activity: 'Uinti'),
    ];
    final w = await open(tester);
    expect(find.byType(SportPicker), findsOneWidget);
    expect(find.text('Viimeksi'.toUpperCase()), findsOneWidget);
    // Viimeksi: uusin ensin.
    final uinti = tester.getTopLeft(find.text('Uinti').first);
    final kori = tester.getTopLeft(find.text('Koripallo').first);
    expect(uinti.dy, kori.dy);
    expect(uinti.dx, lessThan(kori.dx));
    expect(find.textContaining('Näytä kaikki'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'lumik');
    await tester.pump();
    expect(find.text('Lumikenkäily'), findsOneWidget);
    expect(find.text('Uinti'), findsNothing);
    await tester.tap(find.text('Lumikenkäily'));
    await tester.pump();
    expect(w.activity, 'Lumikenkäily');
  });

  testWidgets('Aloita-tuplanapautus ei jätä kelloa tauolle ajassa 0:00', (tester) async {
    // Testikierros 15.11. ilta: toinen napautus osui Tauko-painikkeeseen, ja Treeni valmis tallensi 45:00.
    await open(tester, sport: 'Koripallo');
    await tester.tap(find.text('Aloita'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('swPause')));
    await tester.pump();
    expect(find.descendant(of: find.byKey(const ValueKey('swPause')), matching: find.text('Tauko')), findsOneWidget);
    expect(find.text('Jatka'), findsNothing);
  });

  testWidgets('kaksi napautusta ennen näkymän päivitystä: Aloita ja Jatka ajanottoa käynnistävät kellon', (
    tester,
  ) async {
    await open(tester, sport: 'Koripallo');
    final running = find.descendant(of: find.byKey(const ValueKey('swPause')), matching: find.text('Tauko'));
    await tester.tap(find.text('Aloita'));
    await tester.tap(find.text('Aloita'));
    await tester.pump();
    expect(running, findsOneWidget);
    await tester.tap(find.text('Lopeta'));
    await tester.pump();
    await tester.tap(find.text('Jatka ajanottoa'));
    await tester.tap(find.text('Jatka ajanottoa'));
    await tester.pump();
    expect(running, findsOneWidget);
  });

  testWidgets('vyöhyke vaihtui kesken ajanoton: loppu näkyy treenin omana kellonaikana (3.12.)', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    final now = DateTime.now(), began = now.subtract(const Duration(minutes: 5));
    final w = Workout(date: now, title: 'Koripallo', activity: 'Koripallo', session: 9)
      ..zone = now.timeZoneOffset.inMinutes > 0 ? -420 : 420;
    w
      ..started = w.wallTime(began)
      ..date = dateOnly(w.started!);
    await tester.pumpWidget(
      MaterialApp(
        home: ActivityScreen(
          workout: w,
          draft: {'manual': true, 'swStart': began.toUtc().toIso8601String(), 'swUsed': true},
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Lopeta'));
    await tester.pump();
    final end = w.wallTime(DateTime.now());
    String clock(DateTime d) => fmtClock(TimeOfDay.fromDateTime(d));
    expect(find.text(clock(w.started!)), findsOneWidget);
    expect(find.text(clock(end)), findsOneWidget);
  });

  testWidgets('Ajanotto: aloita, lopeta, alku ja loppu näkyvät; Syötä aika näyttää keston', (tester) async {
    final w = await open(tester, sport: 'Koripallo');
    expect(find.text('Ajanotto'), findsOneWidget);
    expect(find.text('Syötä aika'), findsOneWidget);
    await tester.tap(find.text('Aloita'));
    await tester.pump();
    expect(w.started, isNotNull);
    expect(find.text('Lopeta'), findsOneWidget);
    // Tauko pääpainikkeena, Lopeta reunapainikkeena (kuten GPS-tallennuksessa, käyttäjä 15.11.).
    expect(find.descendant(of: find.byKey(const ValueKey('swPause')), matching: find.text('Tauko')), findsOneWidget);
    expect(tester.widget(find.byKey(const ValueKey('swPause'))), isA<FilledButton>());
    expect(tester.widget(find.byKey(const ValueKey('swStop'))), isA<OutlinedButton>());
    // Treeni valmis! reunapainikkeena kuten salitreenissä (käyttäjä 15.11.).
    expect(tester.widget(find.byKey(const ValueKey('finishActivity'))), isA<OutlinedButton>());
    expect(find.textContaining('alkoi'), findsOneWidget);
    await tester.tap(find.text('Lopeta'));
    await tester.pump();
    expect(find.text('ALKOI'), findsOneWidget);
    expect(find.text('LOPPUI'), findsOneWidget);
    expect(find.text('Jatka ajanottoa'), findsOneWidget);
    // Jokainen sekunti talteen kaikissa lajeissa (koripallokin): ei pyöristystä minuutiksi.
    expect(w.seconds, isNotNull);
    expect(w.seconds, lessThan(60), reason: 'testin ajanotto kesti hetken: tarkka aika, ei 1 min');
    // Lopetettu alle minuutin ajanotto: Treeni valmis kysyy ennen tallennusta (tarkka aika tallentuisi).
    await tester.tap(find.text('Treeni valmis!'));
    await tester.pumpAndSettle();
    expect(find.text('Alle minuutin liikunta'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5)); // ikkunan ulkopuolelle: ei tallenneta, jatketaan
    await tester.pumpAndSettle();
    await tester.tap(find.text('Syötä aika'));
    await tester.pump();
    expect(find.text('KESTO'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Syötä aika: alkuaika ja kesto antavat loppuajan', (tester) async {
    final w = await open(tester, sport: 'Koripallo');
    await tester.tap(find.text('Syötä aika'));
    await tester.pump();
    expect(find.text('ei tiedossa'), findsNWidgets(2), reason: 'ei alkua → ei loppua');
    final d = w.date;
    // Alku asetetaan (kuten kellotaululta): loppu = alku + kesto.
    w.started = DateTime(d.year, d.month, d.day, 17);
    w.minutes = 45;
    await tester.tap(find.byIcon(Icons.add).first); // kesto 50 min
    await tester.pump();
    expect(find.text('17.00'), findsOneWidget);
    expect(find.text('17.50'), findsOneWidget);
  });

  testWidgets('Matkalaji: aloitus GPS / Ajanotto / Syötä itse; edellinen saman lajin kirjaus näkyy', (tester) async {
    ActivityScreen.debugGps = true;
    addTearDown(() => ActivityScreen.debugGps = null);
    store.workouts = [
      Workout(date: DateTime(2026, 11, 3), title: 'Kävely', activity: 'Kävely')
        ..distanceKm = 4.2
        ..minutes = 48,
    ];
    await open(tester, sport: 'Kävely');
    expect(find.text('Aloita GPS:llä'), findsOneWidget);
    expect(find.byKey(const ValueKey('startWatch')), findsOneWidget);
    expect(find.byKey(const ValueKey('startManual')), findsOneWidget);
    expect(find.textContaining('4,2 km'), findsOneWidget);
    expect(find.text('Treeni valmis!'), findsNothing, reason: 'ei vielä kirjaustapaa');
    await tester.tap(find.byKey(const ValueKey('startWatch')));
    await tester.pump();
    expect(find.text('Aloita'), findsOneWidget, reason: 'ajanotto valmiina');
    expect(find.text('Treeni valmis!'), findsOneWidget);
    await tester.tap(find.text('Syötä aika'));
    await tester.pump();
    expect(find.text('AIKA'), findsOneWidget, reason: 'matkalajissa tarkka aika');
    expect(find.text('MATKA'), findsOneWidget);
  });

  testWidgets('Syötä itse suoraan aloituksesta; uusi liikunta: ei fiilistä eikä kellon tietoja sivulla', (
    tester,
  ) async {
    ActivityScreen.debugGps = true;
    settings.watch = true;
    addTearDown(() {
      ActivityScreen.debugGps = null;
      settings.watch = false;
    });
    await open(tester, sport: 'Juoksu');
    await tester.tap(find.byKey(const ValueKey('startManual')));
    await tester.pump();
    expect(find.text('AIKA'), findsOneWidget);
    expect(find.text('MILTÄ TUNTUI?'), findsNothing);
    expect(find.text('KELLON TIEDOT'), findsNothing);
  });

  testWidgets('Alle minuutin kysymys: tallennettu aika on Valmis-napautuksen hetki, ei vastaamisen jälkeinen', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('gievra-liikunta');
    settings.folder = dir.path;
    addTearDown(() {
      settings.folder = null;
      store.workouts = [];
      dir.deleteSync(recursive: true);
    });
    final w = await open(tester, sport: 'Jooga');
    await tester.tap(find.text('Aloita'));
    await tester.pump();
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 1100)));
    await tester.tap(find.text('Treeni valmis!'));
    await tester.pumpAndSettle();
    final shown = find.textContaining('Ajanotto kesti vain');
    expect(shown, findsOneWidget);
    final text = (tester.widget(shown) as Text).data!;
    // Käyttäjä miettii vastausta 2 s: kello ei saa kasvaa sen aikana.
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 2000)));
    await tester.tap(find.widgetWithText(FilledButton, 'Tallenna'));
    for (var k = 0; k < 1000 && find.text('Ohita').evaluate().isEmpty; k++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ohita'));
    for (var k = 0; k < 1000 && find.byType(SavedScreen).evaluate().isEmpty; k++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(SavedScreen), findsOneWidget);
    // Kuormitetulla koneella Valmis-napautus voi osua 2. sekunnille (siemen 77): olennaista on, että tallennettu
    // aika on kysymyksessä näkynyt aika eikä kasva vastaamisen 2 sekunnin aikana.
    final shownSec = int.parse(RegExp(r'0:0(\d)').firstMatch(text)!.group(1)!);
    expect(shownSec, inInclusiveRange(1, 2));
    expect(w.seconds, shownSec, reason: 'kysymyksiin kulunut aika ei lisäänny treeniin');
  });

  testWidgets(
    'Treeni valmis -ikkunan kesto on käynnissä olevan ajanoton aika, ei oletus 45:00 (Android 11 -emulaattori 15.11.)',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('gievra-liikunta');
      settings.folder = dir.path;
      addTearDown(() {
        settings.folder = null;
        store.workouts = [];
        dir.deleteSync(recursive: true);
      });
      await open(tester, sport: 'Jooga');
      await tester.tap(find.text('Aloita'));
      await tester.pump();
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 1100)));
      await tester.tap(find.text('Treeni valmis!'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Tallenna'));
      for (var k = 0; k < 1000 && find.byType(SavedScreen).evaluate().isEmpty; k++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 500));
      // Ajanotto: tallennus heti ja tiivis yhteenveto (käyttäjä 20.11.), jossa kesto on ajanoton aika.
      final sheet = find.byType(SavedScreen);
      expect(sheet, findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.text('45:00')), findsNothing);
      expect(find.descendant(of: sheet, matching: find.textContaining('0:0')), findsWidgets);
    },
  );

  testWidgets('Treeni valmis alareunassa; fiilis ponnahdusikkunassa ennen yhteenvetoa', (tester) async {
    final dir = Directory.systemTemp.createTempSync('gievra-liikunta');
    settings.folder = dir.path;
    addTearDown(() {
      settings.folder = null;
      store.workouts = [];
      dir.deleteSync(recursive: true);
    });
    final w = await open(tester, sport: 'Koripallo');
    final finish = tester.getRect(find.text('Treeni valmis!'));
    expect(finish.bottom, greaterThan(4000 / 2.7 - 80));
    // Ajanottoa ei aloitettu: ilmoitus, Syötä aika vaihtaa käsin syöttöön (ei oletuskestoa huomaamatta).
    await tester.tap(find.text('Treeni valmis!'));
    await tester.pumpAndSettle();
    expect(find.text('Ajanottoa ei ole aloitettu'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Syötä aika'));
    await tester.pumpAndSettle();
    expect(find.text('KESTO'), findsOneWidget);
    await tester.tap(find.text('Treeni valmis!'));
    for (var k = 0; k < 1000 && find.byKey(const ValueKey('face_5')).evaluate().isEmpty; k++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    // Hymiön napautus tallentaa heti (käyttäjä 20.11.).
    await tester.tap(find.byKey(const ValueKey('face_5')));
    for (var k = 0; k < 100 && store.workouts.isEmpty; k++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(w.feeling, 5);
    expect(find.byType(SavedScreen), findsNothing); // itse syötetty: ei yhteenvetoa (käyttäjä 20.11.)
  });

  testWidgets('Yhteenveto: otsikko, vain täytetyt luvut, fiilis rivinä, kellon tiedot -painike, toiminnot alhaalla', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    settings.watch = true;
    addTearDown(() => settings.watch = false);
    final w = Workout(date: DateTime(2026, 11, 7), title: 'Koripallo', activity: 'Koripallo')
      ..minutes = 45
      ..intensity = 'reipas'
      ..feeling = 5
      ..started = DateTime(2026, 11, 7, 18, 2);
    await tester.pumpWidget(MaterialApp(home: SavedScreen(workout: w)));
    await tester.pump(const Duration(milliseconds: 500)); // SavedScreenin suojaviive
    expect(find.text('Giitu! Koripallo tehty'), findsOneWidget);
    expect(find.textContaining('18.02–18.47'), findsOneWidget);
    expect(find.text('45 min'), findsOneWidget);
    expect(find.text('–'), findsNothing, reason: 'ei tyhjiä ruutuja');
    expect(find.text('Fiilis: loistava'), findsOneWidget);
    expect(find.byKey(const ValueKey('fetchWatch')), findsOneWidget);
    expect(find.text('Sulje'), findsOneWidget, reason: 'treeni on jo tallennettu: Sulje, ei Valmis');
    expect(find.text('Tiedosto'), findsOneWidget);
    // Kellon tiedot paneelissa; arvot näkyvät sen jälkeen lukuina.
    w.kcal = 410;
    w.hrAvg = 131;
    await tester.pumpWidget(
      MaterialApp(
        home: SavedScreen(workout: w, key: UniqueKey()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('🔥 410'), findsOneWidget);
    expect(find.text('❤️ 131'), findsOneWidget);
    expect(find.byKey(const ValueKey('fetchWatch')), findsNothing);
    await tester.tap(find.text('Tiedosto'));
    await tester.pumpAndSettle();
    expect(find.text('Tallennettu tiedosto'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mikä laji tämä on? käyttää samaa lajivalintaa: haku ja ruudut; Ohita palauttaa null', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    String? got = 'ei vielä';
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => got = await pickSport(context, '4032 askelta ilman harjoitusta.'),
            child: const Text('avaa'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('avaa'));
    await tester.pumpAndSettle();
    expect(find.text('Mikä laji tämä on?'), findsOneWidget);
    expect(find.byType(SportPicker), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'kävel');
    await tester.pump();
    await tester.tap(find.text('Kävely'));
    await tester.pumpAndSettle();
    expect(got, 'Kävely');
    await tester.tap(find.text('avaa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ohita, älä tuo'));
    await tester.pumpAndSettle();
    expect(got, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Fiiliskysely: takaisin peruu lopetuksen (ei tallennusta), Ohita tallentaa ilman fiilistä', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('gievra-takaisin');
    settings.folder = dir.path;
    addTearDown(() {
      settings.folder = null;
      store.workouts = [];
      dir.deleteSync(recursive: true);
    });
    final w = await open(tester, sport: 'Jooga');
    await tester.tap(find.text('Syötä aika'));
    await tester.pump();
    await tester.tap(find.text('Treeni valmis!'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('finishSkip')), findsOneWidget);
    // Takaisin: kysely sulkeutuu, ollaan yhä kirjauksessa, mitään ei tallennettu.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('finishSkip')), findsNothing);
    expect(find.byType(ActivityScreen), findsOneWidget);
    expect(store.workouts.where((x) => x.activity == 'Jooga'), isEmpty);
    // Ohita: tallentuu ilman fiilistä.
    await tester.tap(find.text('Treeni valmis!'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ohita'));
    for (var k = 0; k < 100 && store.workouts.isEmpty; k++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(SavedScreen), findsNothing); // itse syötetty: ei yhteenvetoa (käyttäjä 20.11.)
    expect(w.feeling, isNull);
  });

  testWidgets('Takaisin tallentamattomalla kirjauksella kysyy: Peruuta jää, Hylkää poistuu', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final w = Workout(date: DateTime(now.year, now.month, now.day), title: 'Jooga', activity: 'Jooga', session: 9);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ActivityScreen(workout: w))),
            child: const Text('avaa'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('avaa'));
    await tester.pumpAndSettle();
    // Muuttamaton: takaisin poistuu suoraan.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ActivityScreen), findsNothing);
    await tester.tap(find.text('avaa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Syötä aika'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Tallennetaanko liikunta?'), findsOneWidget);
    await tester.tap(find.text('Peruuta'));
    await tester.pumpAndSettle();
    expect(find.byType(ActivityScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hylkää'));
    await tester.pumpAndSettle();
    expect(find.byType(ActivityScreen), findsNothing);
  });

  testWidgets('Yön yli: loppu ennen alkua tarkoittaa seuraavaa päivää; kesto pysyy järkevänä', (tester) async {
    final w = await open(tester, sport: 'Jooga');
    await tester.tap(find.text('Syötä aika'));
    await tester.pump();
    final d = w.date;
    var pick = const TimeOfDay(hour: 23, minute: 30);
    ActivityScreen.debugPickTime = () => pick;
    addTearDown(() => ActivityScreen.debugPickTime = null);
    await tester.tap(find.text('ei tiedossa').first);
    await tester.pump();
    expect(w.started, DateTime(d.year, d.month, d.day, 23, 30));
    pick = const TimeOfDay(hour: 0, minute: 10);
    await tester.tap(find.byIcon(Icons.schedule).last);
    await tester.pump();
    expect(w.minutes, 40, reason: '23.30 → 00.10 = 40 min');
    expect(find.text('00.10'), findsOneWidget);
  });

  testWidgets(
    'Alkoi: valittu aloitusaika, jota puhelimen vyöhykkeellä ei ole, tallentuu sellaisenaan (yötesti 5.12.)',
    (tester) async {
      // Keksittyjä liikuntoja toisella vyöhykkeellä kesäaikaan siirtymisen yönä (Helsingissä 28.3.2027 3.00–4.00 ja
      // New Yorkissa 14.3.2027 2.00–3.00 puuttuu). Alku vaihdetaan aukkoon: tiedostoon ei saa tulla tuntia myöhemmin.
      tester.view.physicalSize = const Size(1080, 4000);
      tester.view.devicePixelRatio = 2.7;
      addTearDown(tester.view.reset);
      addTearDown(() => ActivityScreen.debugPickTime = null);
      for (final (day, pick, clock) in [
        ('2027-03-28', const TimeOfDay(hour: 3, minute: 30), '03:30'),
        ('2027-03-14', const TimeOfDay(hour: 2, minute: 30), '02:30'),
      ]) {
        final w = parseWorkout(
          '---\ndate: $day\ntitle: Liikunta\nactivity: Jooga\nstart: 06:00\nzone: +02:00\nduration: 40 min\n---\n',
        );
        await tester.pumpWidget(
          MaterialApp(
            home: ActivityScreen(workout: w, key: UniqueKey()),
          ),
        );
        await tester.pump();
        // Siirretyn kellon ajossa päivä voi olla tänään: uusi liikunta avautuu silloin ajanottoon (yötesti 6.12.).
        if (find.text('Syötä aika').evaluate().isNotEmpty) {
          await tester.tap(find.text('Syötä aika'));
          await tester.pump();
        }
        ActivityScreen.debugPickTime = () => pick;
        await tester.tap(find.text('06.00').first);
        await tester.pump();
        expect(workoutToMarkdown(w), contains('start: $clock\nzone: +02:00\n'), reason: day);
        expect(find.text(clock.replaceAll(':', '.')), findsWidgets, reason: day);
      }
    },
  );

  testWidgets('Käynnissä olevaa ajanottoa ei vaihdeta Syötä aika -tilaan; valinta näkyy', (tester) async {
    await open(tester, sport: 'Jooga');
    await tester.tap(find.text('Aloita'));
    await tester.pump();
    await tester.tap(find.text('Syötä aika'));
    await tester.pump();
    expect(find.text('Lopeta ajanotto ensin.'), findsOneWidget);
    expect(find.text('Lopeta'), findsOneWidget, reason: 'ajanotto yhä näkyvissä');
    await tester.tap(find.text('Lopeta'));
    await tester.pump();
  });

  testWidgets('Uusi liikunta: ei rasitusvalintaa; Tahmea kysyy mikä painoi ja tallentaa syyt (käyttäjä 20.11.)', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('gievra-rasitus');
    settings.folder = dir.path;
    addTearDown(() {
      settings.folder = null;
      store.workouts = [];
      dir.deleteSync(recursive: true);
    });
    final w = await open(tester, sport: 'Koripallo');
    expect(find.text('RASITUS'), findsNothing);
    await tester.tap(find.text('Syötä aika'));
    await tester.pump();
    await tester.tap(find.text('Treeni valmis!'));
    await tester.pumpAndSettle();
    expect(find.text('Rasitus'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('face_2')));
    await tester.pumpAndSettle();
    expect(find.text('Mikä painoi?'), findsOneWidget);
    await tester.tap(find.text('stressi'));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('heavyDone')));
    await tester.tap(find.byKey(const ValueKey('heavyDone')));
    for (var k = 0; k < 100 && store.workouts.isEmpty; k++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect((w.intensity, w.feeling), (null, 2));
    expect(w.dayReasons, ['stressi']);
    // Itse syötetty aika: ei erillistä yhteenvetoa (käyttäjä 20.11.), tallennus ja paluu.
    expect(find.byType(SavedScreen), findsNothing);
    expect(store.workouts, hasLength(1));
  });

  testWidgets(
    'Koskematon kirjaus ei jää luonnokseksi: Androidin sulkema sovellus ei palaa lajiin kysymään tallennusta',
    (tester) async {
      final tmp = Directory.systemTemp.createTempSync('gievra-luonnos');
      ActivityDraft.dirOverride = tmp;
      addTearDown(() {
        ActivityDraft.dirOverride = null;
        tmp.deleteSync(recursive: true);
      });
      await open(tester);
      await tester.tap(find.text('Kävely').first);
      await tester.pump();
      final before = ActivityDraft.debugSaves;
      // Laji valittu, ei muuta: luonnosta ei tallenneta (3 s välein tarkistus).
      await tester.pump(const Duration(seconds: 7));
      expect(ActivityDraft.debugSaves, before);
      // Ajanotto käyntiin: nyt luonnos tallentuu.
      await tester.tap(find.text('Ajanotto'));
      await tester.pump();
      await tester.tap(find.text('Aloita'));
      await tester.pump(const Duration(seconds: 4));
      expect(ActivityDraft.debugSaves, greaterThan(before));
      await tester.pumpWidget(const SizedBox());
    },
  );

  savedScreenGuardTest();
}

// Suojaviive: Treeni valmis -ikkunan pikanapautukset eivät osu Yhteenveto-sivun painikkeisiin (Samsung 15.11.).
void savedScreenGuardTest() {
  testWidgets('Yhteenveto: ensimmäinen 0,45 s ei ota napautuksia (Uusi treeni -läpilyönti)', (tester) async {
    final w = Workout(date: DateTime(2026, 11, 10), title: 'Koko keho A')..minutes = 30;
    bool ignoring() => tester
        .widget<IgnorePointer>(
          find.descendant(of: find.byType(SavedScreen), matching: find.byType(IgnorePointer)).first,
        )
        .ignoring;
    await tester.pumpWidget(MaterialApp(home: SavedScreen(workout: w)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(ignoring(), isTrue);
    await tester.pump(const Duration(milliseconds: 400));
    expect(ignoring(), isFalse);
  });

  testWidgets('Health Connectista lisätty liikunta: Treeni valmis palaa suoraan, ei yhteenvetoa (käyttäjä 20.11.)', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('gievra-hc');
    settings.folder = dir.path;
    addTearDown(() {
      settings.folder = null;
      store.workouts = [];
      dir.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    final y = DateTime.now().subtract(const Duration(days: 1));
    final w = Workout(date: DateTime(y.year, y.month, y.day), title: 'Jooga', activity: 'Jooga', session: 1)
      ..hcId = 'testi-1'
      ..seconds = 1800;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () =>
                  Navigator.of(c).push(MaterialPageRoute(builder: (_) => ActivityScreen(workout: w, manual: true))),
              child: const Text('koti'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('koti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Treeni valmis!'));
    for (var k = 0; k < 1000 && find.text('Ohita').evaluate().isEmpty; k++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ohita'));
    for (var k = 0; k < 1000 && find.text('koti').evaluate().isEmpty; k++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump();
    expect(find.byType(SavedScreen), findsNothing);
    expect(find.text('koti'), findsOneWidget);
    expect(find.textContaining('Tallennettu'), findsOneWidget);
    expect(store.workouts.where((x) => x.hcId == 'testi-1'), hasLength(1));
  });
}
