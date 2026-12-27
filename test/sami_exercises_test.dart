import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treenipaivakirja/anim/cue_lang.dart';
import 'package:treenipaivakirja/anim/cues.dart';
import 'package:treenipaivakirja/anim/cues_se.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/exercise_names_en.dart';
import 'package:treenipaivakirja/exercise_names_se.dart';
import 'package:treenipaivakirja/exercises.dart';
import 'package:treenipaivakirja/injury_data.dart';
import 'package:treenipaivakirja/l10n.dart';
import 'package:treenipaivakirja/models.dart';
import 'package:treenipaivakirja/ui/exercise_guide.dart';
import 'package:treenipaivakirja/ui/injury_screen.dart';
import 'package:treenipaivakirja/ui/widgets.dart';

// Saamenkieliset liikenimet, liikevinkit ja vammatilan ohjeet.
void main() {
  final se = parsePo(File('assets/l10n/se.po').readAsStringSync());
  final en = parsePo(File('assets/l10n/en.po').readAsStringSync());
  setUp(() => debugSetCatalog('se', se, english: en));
  tearDown(() {
    nameMode = 'fi';
    healthTextLang = 'fi';
    debugSetCatalog('fi', const {});
  });

  test('jokaisella liikkeellä on oma saamenkielinen nimi ja yhtä monta vinkkiä kuin suomeksi', () {
    expect(exerciseSami.keys.toSet(), exerciseEnglish.keys.toSet());
    expect(exerciseSami.values.toSet().length, exerciseSami.length, reason: 'kaksi samaa nimeä');
    expect(exerciseCuesSe.keys.toSet(), exerciseCues.keys.toSet());
    for (final e in exerciseCues.entries) {
      expect(exerciseCuesSe[e.key]!.length, e.value.length, reason: e.key);
      expect(exerciseCuesSe[e.key]!.every((x) => x.trim().isNotEmpty), isTrue, reason: e.key);
    }
  });

  test('nimet saameksi, asetuksella englanniksi; muilla kielillä ennallaan', () {
    expect(exerciseLabel('Takakyykky'), 'Čibbesojahallan stákkuin');
    expect(exerciseDisplay('Takakyykky'), 'Čibbesojahallan stákkuin');
    expect(finnishBesideSami('Takakyykky'), 'Takakyykky');
    expect(finnishBesideSami('Face pull'), isNull, reason: 'sama nimi');
    expect(exerciseLabel('Oma liike'), 'Oma liike');
    nameMode = 'both';
    expect(exerciseLabel('Takakyykky'), 'Čibbesojahallan stákkuin (${exerciseEnglish['Takakyykky']})');
    expect(finnishBesideSami('Takakyykky'), isNull);
    nameMode = 'en';
    expect(exerciseLabel('Takakyykky'), exerciseEnglish['Takakyykky']);
    nameMode = 'fi';
    debugSetCatalog('fi', const {});
    expect(exerciseLabel('Takakyykky'), 'Takakyykky');
    expect(finnishBesideSami('Takakyykky'), isNull);
    debugSetCatalog('en', en);
    expect(exerciseLabel('Takakyykky'), exerciseEnglish['Takakyykky']);
  });

  test('haku löytää saameksi, myös ilman erikoismerkkejä, sekä suomeksi ja englanniksi', () {
    for (final q in ['Čibbesojahallan stá', 'cibbesojahallan sta', 'takakyy', 'back squat']) {
      expect(matchesSearch('Takakyykky', q), isTrue, reason: q);
    }
    debugSetCatalog('fi', const {});
    expect(matchesSearch('Takakyykky', 'cibbeso'), isFalse, reason: 'vain saamenkielisessä käyttöliittymässä');
  });

  test('tiedostoon liikkeen nimi aina suomeksi', () {
    final w = Workout(date: DateTime(2026, 12, 1), title: 'Treeni')
      ..exercises.add(ExerciseEntry('Takakyykky')..sets.add(SetEntry(60, 5)));
    final md = workoutToMarkdown(w);
    expect(md, contains('Takakyykky'));
    expect(md, isNot(contains('Čibbe')));
  });

  test('vinkit ja vammatekstit valitulla kielellä', () {
    healthTextLang = 'se';
    expect(cuesFor('Takakyykky'), exerciseCuesSe['Takakyykky']);
    for (final r in injuryRegions) {
      for (final x in [r.name, r.explanation, r.tendon, ...r.modify.values].whereType<String>()) {
        if (x.isNotEmpty) expect(t(x), isNot(x), reason: 'kääntämättä: $x');
      }
    }
    final r = injuryRegions.first;
    healthTextLang = 'fi';
    expect(cuesFor('Takakyykky'), exerciseCues['Takakyykky']);
    expect(t(r.name), r.name);
    healthTextLang = 'en';
    expect(t(r.name), en[r.name]);
    // Asetus säilyy tiedostossa.
    final s = Settings()..healthLang = 'se';
    expect((Settings()..applyMarkdown(s.settingsToMarkdown())).healthLang, 'se');
  });

  testWidgets('nimen alla suomi, eikä mikään ylitä kapeaa ruutua suurella tekstillä', (tester) async {
    tester.view.physicalSize = const Size(320, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    healthTextLang = 'se';
    await tester.pumpWidget(
      MaterialApp(
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: w!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(child: Column(children: [for (final e in exerciseSami.keys) ExName(e)])),
        ),
      ),
    );
    expect(find.text('(Takakyykky)'), findsOneWidget);
    expect(tester.takeException(), isNull);
    showExerciseGuide(tester.element(find.text('(Takakyykky)')), 'Takakyykky');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(exerciseCuesSe['Takakyykky']!.first), findsOneWidget);
    expect(find.text('Takakyykky · ${exerciseEnglish['Takakyykky']}'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pitkä nimi ei katkea yläpalkissa pienellä tekstillä', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final e in exerciseSami.keys) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              leading: const BackButton(),
              title: BarTitle(ExName(e)),
              actions: [for (var i = 0; i < 2; i++) IconButton(onPressed: () {}, icon: const Icon(Icons.help_outline))],
            ),
          ),
        ),
      );
      final p = tester.renderObject<RenderParagraph>(find.text(exerciseSami[e]!));
      expect(p.didExceedMaxLines || p.size.width < p.getMaxIntrinsicWidth(double.infinity) - 0.5, isFalse, reason: e);
    }
  });

  testWidgets('vammatila: siedetyt liikkeet käyttöliittymän kielellä, ei väliviivoja tekstinä', (tester) async {
    tester.view.physicalSize = const Size(360, 9000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    healthTextLang = 'se';
    await tester.pumpWidget(const MaterialApp(home: InjuryScreen(initial: [])));
    final r = injuryRegions.first;
    await tester.tap(find.text(t(r.name)));
    await tester.tap(find.byIcon(Icons.speed));
    await tester.tap(find.byIcon(Icons.warning_amber));
    await tester.pumpAndSettle();
    expect(r.recommended, contains('Käsipainosoutu'));
    expect(find.textContaining('Käsipainosoutu'), findsNothing);
    expect(find.textContaining(exerciseSami['Käsipainosoutu']!), findsWidgets);
    expect(find.text('---'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('lääkärin ohjeet ja kipuasteikko: käännetty, valitulla ohjeiden kielellä, ei lähdekoodeja', () {
    final all = [
      for (final (title, items) in [...injuryGeneralRules, ...injuryRedFlags]) ...[title, ...items],
    ];
    expect(all.length, greaterThan(30));
    int bolds(String x) => '**'.allMatches(x).length;
    for (final x in all) {
      expect(x, isNot(matches(RegExp(r'\bS\d+\b|käyttäjältä|Ehdota|---'))));
      for (final (lang, map) in [('se', se), ('en', en)]) {
        expect(map[x], isNotNull, reason: '$lang: $x');
        expect(bolds(map[x]!), bolds(x), reason: '$lang: $x');
        // Rajat (kipu 0–10, prosentit, viikot) samat kaikilla kielillä.
        List<String> nums(String s) => [for (final m in RegExp(r'\d+').allMatches(s)) m[0]!]..sort();
        expect(nums(map[x]!), nums(x), reason: '$lang: $x');
      }
    }
    final x = injuryRedFlags.first.$2.first;
    healthTextLang = 'se';
    expect(t(x), se[x]);
    healthTextLang = 'fi';
    expect(t(x), x);
    healthTextLang = 'en';
    expect(t(x), en[x]);
    debugSetCatalog('en', en);
    expect(t(x), en[x]);
  });

  testWidgets('yläpalkin rinnakkaisnimi luettava tai pois, ei kutistettuna', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final shown = <String>{}, hidden = <String>{}; // tavallisella tekstillä
    for (final scale in [1.0, 2.0]) {
      for (final e in exerciseSami.keys) {
        await tester.pumpWidget(
          MaterialApp(
            builder: (c, w) => MediaQuery(
              data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
              child: w!,
            ),
            home: Scaffold(
              appBar: AppBar(
                leading: const BackButton(),
                title: BarExName(e),
                actions: [
                  for (var i = 0; i < 2; i++) IconButton(onPressed: () {}, icon: const Icon(Icons.help_outline)),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: '$e $scale');
        expect(find.text(exerciseSami[e]!), findsOneWidget);
        final second = find.text('($e)');
        if (scale == 1.0) (second.evaluate().isEmpty ? hidden : shown).add(e);
        if (second.evaluate().isEmpty) continue;
        expect(
          find.ancestor(of: second, matching: find.byType(FittedBox)),
          findsNothing,
          reason: e,
        );
        final p = tester.renderObject<RenderParagraph>(second);
        expect(p.size.width, greaterThanOrEqualTo(p.getMaxIntrinsicWidth(double.infinity) - 0.5), reason: e);
      }
    }
    // Testifontin merkit ovat neliöitä, joten puhelimessa mahtuu useampi.
    expect(shown, contains('Takakyykky'));
    expect(hidden, isNotEmpty);
    expect(shown.every((e) => e.length <= 25), isTrue);
  });
}
