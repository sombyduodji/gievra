import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../sleep.dart' show sleepData;
import '../app_state.dart';
import '../auto_backup.dart';
import '../body.dart';
import '../daily_steps.dart';
import '../csv_export.dart';
import '../garmin_import.dart';
import '../import_detect.dart';
import '../import_export.dart';
import '../injuries.dart' show injuryById, injuryShortName;
import '../models.dart';
import '../open_files.dart' show OpenedFile;
import '../save_verified.dart';
import '../theme.dart';
import 'bug_report.dart';
import 'health_bulk_ui.dart';
import 'health_import.dart' show HealthImportButton;
import 'program_template.dart' show importTemplate, templateMaxBytes;
import 'widgets.dart';
import '../l10n.dart';
import '../picker_guard.dart';
import '../temp_cleanup.dart';
import 'landscape.dart';

/// Tuonti muista sovelluksista ja oma varmuuskopio (zip .md-tiedostoista).
class ImportExportScreen extends StatefulWidget {
  const ImportExportScreen({super.key, this.opened});

  /// Toisesta sovelluksesta avattu tai jaettu tiedosto: tuodaan heti kuten Tuo tiedosto -painikkeella valittu.
  final OpenedFile? opened;
  @override
  State<ImportExportScreen> createState() => _ImportExportScreenState();
}

class _ImportExportScreenState extends State<ImportExportScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final f = widget.opened;
    if (f != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _run(() async {
          checkImportSize(f.tooLarge ? f.size : f.bytes.length);
          await _importOne(f.name, f.bytes);
        }),
      );
    }
  }

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _run(Future<void> Function() f) async {
    // Nopea tuplanapautus ehtii ennen kuin rivit poistuvat käytöstä: toinen vienti poistaisi ensimmäisen
    // väliaikaistiedoston, ja tallennus epäonnistuisi (jäljelle jäi 0 tavun tiedosto).
    if (_busy) return;
    setState(() => _busy = true);
    holdPickedFiles();
    try {
      await f();
    } catch (e) {
      if (mounted) _snack(t('Virhe: {0}', [errorText(e)]));
    } finally {
      // Valitut tiedostot on jo luettu muistiin: valitsimen kopiot pois (myös peruttaessa tai virheen jälkeen), ellei
      // jokin muu tuonti tai vikailmoitus vielä käytä niitä.
      await releasePickedFiles();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<PlatformFile?> _pick(List<String> ext) async {
    final files = (await pickOnce(() => FilePicker.pickFiles(dialogTitle: t('Valitse tiedosto'))) ?? const []);
    if (files.isEmpty) return null;
    final f = files.first;
    final e = (f.extension ?? '').toLowerCase().replaceAll('.', '');
    if (!ext.contains(e)) {
      _snack(t('Odotettiin tiedostoa: {0}', [ext.map((x) => '.$x').join(' / ')]));
      return null;
    }
    return f;
  }

  /// Tuo tiedosto: yksi painike, tyyppi tunnistetaan sisällöstä (FitNotes, Garmin, Gievran varmuuskopio,
  /// .md-treenit, ohjelmapohja). Useampi .md-tiedosto kerralla tuodaan yhdessä.
  Future<void> _importAny() => _run(() async {
    final files = (await pickOnce(() => FilePicker.pickFiles(dialogTitle: t('Valitse tuotava tiedosto'))) ?? const []);
    if (files.isEmpty) return;
    for (final f in files) {
      checkImportSize(await f.xFile.length());
    }
    final picked = [for (final f in files) (f.name, await f.xFile.readAsBytes())];
    final kinds = [for (final (n, b) in picked) detectImport(n, b)];
    if (picked.length > 1) {
      if (kinds.every((k) => k == ImportKind.md)) {
        await _preview(readMdBytes({for (final (n, b) in picked) n: b}));
      } else {
        _snack(t('Valitse yksi tiedosto kerrallaan (useampi vain .md-treenitiedostoina).'));
      }
      return;
    }
    final (name, bytes) = picked.single;
    await _importOne(name, bytes, kinds.single);
  });

  /// Yksi tiedosto: tyyppi sisällöstä (ja nimestä), sitten esikatselu tai oma näkymänsä.
  Future<void> _importOne(String name, Uint8List bytes, [ImportKind? kind]) async {
    switch (kind ?? detectImport(name, bytes)) {
      case ImportKind.fitnotes:
        await _importFitnotesBytes(bytes);
      case ImportKind.garmin:
        await _importGarminText(utf8.decode(bytes, allowMalformed: true));
      case ImportKind.gievraZip:
        await _preview(readZip(bytes));
      case ImportKind.md:
        await _preview(readMdBytes({name: bytes}));
      case ImportKind.template:
        // Pohja on pieni tekstitiedosto: yli 1 Mt ei ole pohja (sama raja kuin pohjan valitsimessa; yötesti 17.11.:
        // avattu tai tuotu .gmd jäsennettiin aiemmin 500 Mt:iin asti).
        if (mounted) {
          await importTemplate(
            context,
            text: bytes.length > templateMaxBytes ? '' : utf8.decode(bytes, allowMalformed: true),
          );
        }
      case ImportKind.mapPack:
        _snack(t('Tämä on karttapaketti: tuo se Kartat-sivulla (Tuo tiedostosta).'));
      case ImportKind.gievraCsv:
        _snack(
          t('Tämä on Gievran luettava CSV-vienti, ei varmuuskopio: sitä ei voi tuoda. Käytä varmuuskopiota (.zip).'),
        );
      case ImportKind.unknown:
        _snack(
          t(
            'Tiedostoa ei tunnistettu. Tuettu: FitNotes (.fitnotes), Garmin Connect (.csv), Gievran varmuuskopio (.zip), .md-treenit ja ohjelmapohja (.gmd).',
          ),
        );
    }
  }

  Future<void> _importFitnotesBytes(List<int> bytes) async {
    // SQLite tarvitsee tiedostopolun: kopioidaan väliaikaiskansioon.
    final tmp = File(p.join((await getTemporaryDirectory()).path, fitnotesImportTmp));
    await tmp.writeAsBytes(bytes);
    try {
      final ImportResult r;
      try {
        r = await readFitnotes(tmp.path, translate: true);
      } on UnsupportedError catch (e) {
        throw FormatException(e.message ?? '');
      } catch (e) {
        // Vioittunut tai muu SQLite-tiedosto: SQLiten oma englanninkielinen virhe koko SQL-lauseineen ei kerro
        // käyttäjälle mitään (yötesti 17.12.). Alkuperäinen virhe vain lokiin.
        debugPrint('FitNotes-tuonti: $e');
        throw FormatException(
          fi('FitNotes-tiedostoa ei voitu lukea. Tiedosto voi olla vioittunut, tai se ei ole FitNotesin varmuuskopio.'),
        );
      }
      await _preview(r);
    } finally {
      if (await tmp.exists()) await tmp.delete();
    }
  }

  Future<void> _importGarminText(String text) async {
    // Tunnistamattomat lajit: käyttäjä valitsee parin (tai ohittaa), ei arvata.
    final choices = <String, String?>{};
    for (final (type, n) in garminUnknownTypes(text)) {
      if (!mounted) return;
      choices[type.toLowerCase()] = await _askSport(type, n);
    }
    final (r, skipped) = readGarminCsv(text, store.workouts, choices: choices);
    if (r.workouts.isEmpty) {
      _snack(t('Tiedostosta ei löytynyt Garmin-suorituksia. Vie CSV Garmin Connectin Suoritukset-sivulta.'));
      return;
    }
    if (skipped > 0) _snack(t('Ohitettiin {0} voimaharjoittelua: salitreenit kirjataan Gievrassa.', [skipped]));
    // Liikunta näkyviin, jos se on asetuksista pois.
    if (!settings.sports) settings.setSports(true);
    if (!settings.watch && r.workouts.any((w) => w.hrAvg != null || w.kcal != null)) settings.setWatch(true);
    await _preview(r);
  }

  /// Mikä Gievran laji vastaa toisen sovelluksen lajia [type] ([n] suoritusta)? null = ohita (ei tuoda).
  Future<String?> _askSport(String type, int n) =>
      pickSport(context, t('Gievra ei tunnista lajia "{0}" ({1} suoritusta). Valitse lähin laji:', [type, n]));

  Future<void> _importZip() => _run(() async {
    final f = await _pick(['zip']);
    if (f == null) return;
    checkImportSize(await f.xFile.length());
    await _preview(readZip(await f.xFile.readAsBytes()));
  });

  Future<void> _export() => _run(() async {
    final bytes = await exportZip();
    final r = await saveVerified(
      bytes,
      fileName: 'gievra-${isoDate(DateTime.now())}.zip',
      mime: 'application/zip',
      title: t('Tallenna varmuuskopio'),
    );
    if (r == null) return;
    if (!r.saved) {
      if (mounted) _snack(t('Varmuuskopion tallennus epäonnistui. Automaattiset varmuuskopiot säilytetään.'));
      return;
    }
    if (!r.verified) {
      if (mounted) {
        _snack(
          t('Varmuuskopio tallennettu, mutta sitä ei voitu lukea takaisin. Automaattiset varmuuskopiot säilytetään.'),
        );
      }
      return;
    }
    // Oma täysi varmuuskopio korvaa sovelluksen automaattiset (backup/-kansio), kun se on varmasti kirjoitettu.
    await autoBackup.deleteAll();
    if (mounted) {
      final n = store.workouts.length;
      _snack(n == 1 ? t('Varmuuskopio tallennettu (1 treeni).') : t('Varmuuskopio tallennettu ({0} treeniä).', [n]));
    }
  });

  /// Luettava vienti (CSV) käyttäjän kielellä: käyttäjä valitsee, mitä jaetaan ja miltä ajalta.
  Future<void> _exportCsv() async {
    final today = dateOnly(DateTime.now());
    var period = 90; // päiviä; 0 = kaikki, -1 = oma aikaväli
    DateTimeRange? custom;
    var gym = true, cardio = true, body = false, notes = false, steps = false, sleep = false;
    final hasBody = settings.body.weights.isNotEmpty;
    // Askeleet valittavissa, kun päivän askeleet ovat päällä tai niitä on tallennettu (luettu käynnistyessä).
    final hasSteps = settings.dailySteps || dailySteps.days.isNotEmpty;
    final hasSleep = sleepData.nights.isNotEmpty;
    DateTime from() => switch (period) {
      0 => DateTime(1900),
      -1 => custom?.start ?? today,
      _ => addDays(today, 1 - period),
    };
    DateTime to() => period == -1 ? custom?.end ?? today : today;
    CsvExportOptions opts() => CsvExportOptions(
      from: from(),
      to: to(),
      gym: gym,
      cardio: cardio,
      body: body && hasBody,
      notes: notes,
      steps: steps && hasSteps,
      sleep: sleep && hasSleep,
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          final files = buildCsvExport(
            store.workouts,
            settings.body,
            opts(),
            steps: dailySteps.days,
            sleep: sleepData.nights,
          );
          final cs = Theme.of(ctx).colorScheme;
          return AlertDialog(
            scrollable: true,
            title: Text(t('Vie luettavaksi tai taulukkoon')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Sami.yellow.withValues(alpha: .15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    t(
                      '⚠️ Tämä on luettava vienti käyttöliittymän kielellä (CSV: Excel, LibreOffice, Google Sheets, '
                      'valmentaja tai toinen sovellus), ei varmuuskopio. Siirtoon toiseen puhelimeen ja palautukseen '
                      'käytä varmuuskopiota (.zip).',
                    ),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(height: 10),
                Text(t('Aikaväli'), style: const TextStyle(fontWeight: FontWeight.w600)),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final (d, l) in [
                      (30, t('30 päivää')),
                      (90, t('90 päivää')),
                      (365, t('12 kuukautta')),
                      (0, t('Kaikki')),
                    ])
                      ChoiceChip(label: Text(l), selected: period == d, onSelected: (_) => setDialog(() => period = d)),
                    ChoiceChip(
                      label: Text(
                        period == -1 && custom != null
                            ? '${shortDate(custom!.start)} – ${shortDate(custom!.end)}'
                            : t('Valitse päivät'),
                      ),
                      selected: period == -1,
                      onSelected: (_) async {
                        final r = await showDateRangePicker(
                          context: ctx,
                          firstDate: DateTime(2000),
                          lastDate: today,
                          initialDateRange: custom,
                        );
                        if (r != null) setDialog(() => (period, custom) = (-1, r));
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(t('Mitä viedään'), style: const TextStyle(fontWeight: FontWeight.w600)),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: gym,
                  onChanged: (v) => setDialog(() => gym = v ?? false),
                  title: WordFit(t('Salitreenit: sarjat, painot ja toistot')),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: cardio,
                  onChanged: (v) => setDialog(() => cardio = v ?? false),
                  title: WordFit(t('Liikunta: laji, kesto, matka, vauhti, syke')),
                ),
                if (hasBody)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: body,
                    onChanged: (v) => setDialog(() => body = v ?? false),
                    title: WordFit(t('Punnitukset ja pituus')),
                    subtitle: WordFit(t('Terveystietoa: jaa harkiten.'), style: TextStyle(color: cs.error)),
                  ),
                if (hasSteps)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: steps,
                    onChanged: (v) => setDialog(() => steps = v ?? false),
                    title: WordFit(t('Päivän askeleet')),
                    subtitle: WordFit(t('Terveystietoa: jaa harkiten.'), style: TextStyle(color: cs.error)),
                  ),
                if (hasSleep)
                  CheckboxListTile(
                    key: const ValueKey('csvSleep'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: sleep,
                    onChanged: (v) => setDialog(() => sleep = v ?? false),
                    title: WordFit(t('Yöunet')),
                    subtitle: WordFit(t('Terveystietoa: jaa harkiten.'), style: TextStyle(color: cs.error)),
                  ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: notes,
                  onChanged: (v) => setDialog(() => notes = v ?? false),
                  title: WordFit(t('Muistiinpanot')),
                  subtitle: WordFit(t('Omat tekstisi treeneistä: voivat olla yksityisiä.')),
                ),
                const SizedBox(height: 6),
                Text(
                  files.isEmpty
                      ? t('Valitulla aikavälillä ei ole vietävää.')
                      : files
                            .map(
                              (f) => f.rows == 1 ? t('{0}: 1 rivi', [f.name]) : t('{0}: {1} riviä', [f.name, f.rows]),
                            )
                            .join('\n'),
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Peruuta'))),
              FilledButton(onPressed: files.isEmpty ? null : () => Navigator.pop(ctx, true), child: Text(t('Vie'))),
            ],
          );
        },
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      final files = buildCsvExport(
        store.workouts,
        settings.body,
        opts(),
        steps: dailySteps.days,
        sleep: sleepData.nights,
      );
      final stamp = isoDate(today);
      final (name, bytes) = files.length == 1
          ? ('gievra-${files.single.name.replaceAll('.csv', '')}-$stamp.csv', utf8.encode(files.single.text))
          : ('gievra-csv-$stamp.zip', csvZip(files));
      final uri = await pickOnce(
        () => FilePicker.saveFile(fileName: name, bytes: Uint8List.fromList(bytes), dialogTitle: t('Tallenna vienti')),
      );
      if (uri != null && mounted) _snack(t('Vienti tallennettu.'));
    });
  }

  Future<void> _exportFitnotes() => _run(() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Vie FitNotes-muotoon (kokeellinen)')),
        content: Text(
          t(
            'Tekee FitNotes-varmuuskopion, jonka voi palauttaa FitNotesissa (Asetukset → Varmuuskopio '
            '→ Palauta). Palautus korvaa FitNotesin nykyiset tiedot. Suomennetut liikkeet saavat '
            'takaisin englanninkieliset nimensä. Muistiinpanot ja lämmittely tallentuvat '
            'treenikommentteihin, kehonpaino mittauksiin.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Peruuta'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('Vie'))),
        ],
      ),
    );
    if (ok != true) return;
    final tmp = p.join((await getTemporaryDirectory()).path, fitnotesExportTmp);
    final file = File(tmp);
    final int sets;
    final Uri? uri;
    // Väliaikainen kopio (terveystietoja) pois myös, jos kirjoitus tai tallennusdialogi kaatuu (yötesti 18.12.).
    try {
      sets = await writeFitnotes(tmp, store.workouts, weighIns: settings.body.weights);
      uri = await pickOnce<Uri?>(
        () async => FilePicker.saveFile(
          fileName: 'FitNotes_Backup_${isoDate(DateTime.now())}.fitnotes',
          bytes: await file.readAsBytes(),
          dialogTitle: t('Tallenna FitNotes-varmuuskopio'),
        ),
      );
    } finally {
      if (await file.exists()) await file.delete();
    }
    if (uri != null && mounted) _snack(t('Viety {0} treeniä, {1} sarjaa.', [store.workouts.length, sets]));
  });

  /// Testeille: tuonnin yhteenveto ilman tiedostovalitsinta.
  @visibleForTesting
  Future<void> previewForTest(ImportResult r) => _preview(r);

  Future<void> _preview(ImportResult r) async {
    if (!mounted) return;
    if (r.workouts.isEmpty && r.bodyMd == null && r.stepsMd == null && r.unreadable.isEmpty) {
      _snack(t('Tiedostosta ei löytynyt treenejä.'));
      return;
    }
    final cs = Theme.of(context).colorScheme;
    final newCount = r.workouts.length - r.existing;
    // Punnitukset: uusia ovat päivät, joilta Gievrassa ei vielä ole punnitusta (olemassa olevat säilyvät).
    final weighIns = r.bodyMd == null ? const <DateTime, double>{} : parseBody(r.bodyMd!).weights;
    final newWeighIns = weighIns.keys.where((d) => !settings.body.weights.containsKey(d)).length;
    var enableTracker = !settings.bodyTracker && newWeighIns > 0;
    // Askelpäivät: uusia ovat päivät, joita tällä laitteella ei vielä ole (olemassa olevat säilyvät).
    final stepDays = r.stepsMd == null ? const <DateTime, int>{} : parseSteps(r.stepsMd!).$1;
    final newStepDays = stepDays.keys.where((d) => !dailySteps.days.containsKey(d)).length;
    // Vammatila ei tule yhdistettäessä itsestään (vanha vamma voi olla jo parantunut): oletuksena pois.
    final injuries = newInjuries(r);
    var enableInjuries = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          scrollable: true,
          title: Text(
            t('Tuo: {0}', [r.source == '.md-tiedostot' ? t('.md-tiedostot') : r.source]),
          ), // yötesti 16.11.: oli suomeksi
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _row(t('Treenejä'), '${r.workouts.length}'),
              if (r.sets > 0 || r.workouts.every((w) => w.activity == null)) _row(t('Sarjoja'), '${r.sets}'),
              if (r.workouts.any((w) => w.activity != null)) _row(t('Liikuntaa'), _cardioSummary(r)),
              if (r.first != null)
                _row(t('Aikaväli'), '${_noBreak(isoDate(r.first!))} – ${_noBreak(isoDate(r.last!))}'),
              // Päivän askeleet (askeleet.md): puuttuvat päivät lisätään, tämän laitteen luvut pysyvät.
              if (r.stepsMd != null)
                _row(
                  t('Askelpäiviä'),
                  newStepDays == stepDays.length
                      ? '${stepDays.length}'
                      : t('{0} (uusia {1})', [stepDays.length, newStepDays]),
                ),
              // Punnitukset (kaikki päivät) kehonpaino.md:hen; vanha laskuri vain, jos punnituksia ei ole erikseen.
              if (r.bodyMd != null)
                _row(
                  t('Punnituksia'),
                  newWeighIns == weighIns.length
                      ? '${weighIns.length}'
                      : t('{0} (uusia {1})', [weighIns.length, newWeighIns]),
                )
              else if (r.bodyweights > 0)
                _row(t('Kehonpainoja'), '${r.bodyweights}'),
              if (!settings.bodyTracker && newWeighIns > 0)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: enableTracker,
                  onChanged: (v) => setDialog(() => enableTracker = v ?? false),
                  title: WordFit(t('Ota kehonpainon seuranta käyttöön')),
                  subtitle: WordFit(t('Paino ja painoindeksi tilastoissa, tämän päivän paino etusivulla.')),
                ),
              if (injuries.isNotEmpty)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: enableInjuries,
                  onChanged: (v) => setDialog(() => enableInjuries = v ?? false),
                  title: WordFit(t('Ota vammatila käyttöön')),
                  subtitle: WordFit(
                    t('Varmuuskopiossa: {0}. Valitse vain, jos vaiva on yhä ajankohtainen.', [
                      {for (final id in injuries) injuryShortName(t(injuryById(id)!.name))}.join(', '),
                    ]),
                  ),
                ),
              if (r.cardioNotes > 0) _row(t('Kardio/aika muistiinpanoihin'), '${r.cardioNotes}'),
              if (r.newExercises.isNotEmpty) _row(t('Uusia omia liikkeitä'), '${r.newExercises.length}'),
              if (r.settingsMd != null) _row(t('Asetukset'), restoresAll(r) ? t('palautetaan') : t('yhdistetään')),
              if (r.programMd != null)
                _row(
                  t('Ohjelma'),
                  restoresAll(r) ? t('palautetaan') : (settings.program == null ? t('tuodaan') : t('nykyinen säilyy')),
                ),
              if (r.savedPrograms.isNotEmpty) _row(t('Tallennetut ohjelmat'), '${r.savedPrograms.length}'),
              // Väärä merkistö luettiin korjattuna; lukukelvottomat voi lähettää ongelmaraporttina.
              if (r.repaired > 0) _row(t('Merkistö korjattu'), '${r.repaired}'),
              if (r.unreadable.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  t('Treenitiedostoja ei voitu lukea: {0}', [r.unreadable.length]),
                  style: TextStyle(color: redText(context), fontWeight: FontWeight.w600),
                ),
                for (final e in r.unreadableWhy.entries.take(8))
                  Text('${e.key}: ${e.value}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                if (r.unreadable.length > 8) Text('…', style: TextStyle(color: cs.onSurfaceVariant)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _reportUnreadable(r),
                    icon: const Icon(Icons.mail_outline, size: 18),
                    label: Text(t('Lähetä ongelmaraportti')),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              if (r.existing > 0)
                Text(
                  r.existing == 1
                      ? t('1 treeni on jo päiväkirjassa. Sitä ei muuteta.')
                      : t('{0} treeniä on jo päiväkirjassa. Niitä ei muuteta.', [r.existing]),
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              Text(
                newWeighIns > 0
                    ? _weighInText(
                        newCount,
                        newWeighIns,
                        oneOne: t('Tuodaan 1 uusi treeni ja 1 punnitus.'),
                        oneMany: t('Tuodaan 1 uusi treeni ja {0} punnitusta.', [newWeighIns]),
                        manyOne: t('Tuodaan {0} uutta treeniä ja 1 punnitus.', [newCount]),
                        manyMany: t('Tuodaan {0} uutta treeniä ja {1} punnitusta.', [newCount, newWeighIns]),
                      )
                    : newCount == 1
                    ? t('Tuodaan 1 uusi treeni.')
                    : t('Tuodaan {0} uutta treeniä.', [newCount]),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (newStepDays > 0) Text(t('Lisäksi {0} askelpäivää.', [newStepDays])),
              if (r.newExercises.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  t('Omat liikkeet: {0}', [
                    '${r.newExercises.keys.take(12).join(', ')}${r.newExercises.length > 12 ? '…' : ''}',
                  ]),
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Peruuta'))),
            // Tuotavaa on, jos on uusia treenejä, punnituksia tai askelpäiviä (esim. FitNotes-tuonti uudelleen
            // punnitusten takia tai varmuuskopio, josta tulee vain askeleita).
            FilledButton(
              onPressed: newCount == 0 && newWeighIns == 0 && newStepDays == 0 ? null : () => Navigator.pop(ctx, true),
              child: Text(t('Tuo')),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final n = await applyImport(r, addInjuries: enableInjuries);
    if (enableTracker) settings.setBodyTracker(true);
    if (mounted) {
      _snack(
        newWeighIns > 0
            ? _weighInText(
                n,
                newWeighIns,
                oneOne: t('Tuotiin 1 treeni ja 1 punnitus. Giitu!'),
                oneMany: t('Tuotiin 1 treeni ja {0} punnitusta. Giitu!', [newWeighIns]),
                manyOne: t('Tuotiin {0} treeniä ja 1 punnitus. Giitu!', [n]),
                manyMany: t('Tuotiin {0} treeniä ja {1} punnitusta. Giitu!', [n, newWeighIns]),
              )
            : n == 1
            ? t('Tuotiin 1 treeni. Giitu!')
            : t('Tuotiin {0} treeniä. Giitu!', [n]),
      );
    }
  }

  /// Treenien ja punnitusten määrä yhteen ja monikkoon (yötesti 17.12.: "1 punnitusta" / "1 weigh-ins"). Kaikki
  /// neljä lausetta kokonaisina, jotta kääntäjä voi taivuttaa verbin ja sanat (pohjoissaame).
  static String _weighInText(
    int workouts,
    int weighIns, {
    required String oneOne,
    required String oneMany,
    required String manyOne,
    required String manyMany,
  }) => workouts == 1 ? (weighIns == 1 ? oneOne : oneMany) : (weighIns == 1 ? manyOne : manyMany);

  /// Lukukelvottomat tiedostot sellaisinaan (alkuperäiset tavut) ongelmaraportin liitteiksi.
  Future<void> _reportUnreadable(ImportResult r) async {
    final dir = Directory(p.join((await getTemporaryDirectory()).path, 'unreadable'));
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    final attach = <(String, String)>[];
    for (final e in r.unreadable.entries) {
      final f = File(p.join(dir.path, p.basename(e.key)));
      await f.writeAsBytes(e.value);
      attach.add((p.basename(e.key), f.path));
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BugReportScreen(
          type: 'import',
          attach: attach,
          description: t('Treenitiedostoja ei voitu lukea: {0}', [
            [for (final e in r.unreadableWhy.entries) '${e.key} (${e.value})'].join('; '),
          ]),
        ),
      ),
    );
  }

  // Wrap: jos arvo ei mahdu otsikon viereen, se siirtyy seuraavalle riville (pitkä aikaväli rivittyy viivan
  // kohdalta), eikä otsikko katkea keskeltä sanaa ("Date rang⏎e"; yötesti 30.11., käyttäjä 30.11.). Ei LayoutBuilderia:
  // AlertDialog mittaa sisältönsä (intrinsic).
  Widget _row(String a, String b) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        children: [
          Text(a),
          Text(b, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget tile(IconData i, Color tone, String t, String s, VoidCallback f) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: IconTile(i, tone, size: 38),
          title: WordFit(t, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: WordFit(s, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          onTap: _busy ? null : f,
        ),
      ),
    );
    return Scaffold(
      appBar: LandscapeBar(title: BarTitle(Text(t('Tuonti, vienti ja varmuuskopio')))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
        children: [
          // Aina paikallaan (tyhjänä, kun ei käynnissä): listaan lisätty rivi siirtäisi painikkeita, jolloin
          // napautuksen korostus välähtäisi väärässä painikkeessa.
          SizedBox(height: 4, child: _busy ? const LinearProgressIndicator() : null),
          SectionLabel(t('Tuo')),
          tile(
            Icons.file_open_outlined,
            blueText(context),
            t('Tuo tiedosto'),
            t(
              'Sovellus tunnistaa tiedoston itse: FitNotes (.fitnotes, FitNotes: Asetukset → Varmuuskopio), '
              'Garmin Connect (.csv, Suoritukset → Vie CSV), Gievran varmuuskopio (.zip), .md-treenit tai '
              'ohjelmapohja (.gmd). Olemassa olevia päiviä ei ylikirjoiteta.',
            ),
            _importAny,
          ),
          if (HealthImportButton.available)
            tile(
              Icons.monitor_heart_outlined,
              redText(context),
              t('Tuo Health Connectista'),
              t(
                'Kaikki kellon tai muun sovelluksen Health Connectiin tallentamat harjoitukset kerralla, esim. '
                'sovelluksesta, jolla ei ole omaa vientiä. Valitset listasta tuotavat; jo Gievrassa olevat jätetään pois.',
              ),
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HealthBulkImportScreen())),
            ),
          SectionLabel(t('Gievran varmuuskopio')),
          tile(
            Icons.archive_outlined,
            greenText(context),
            t('Vie varmuuskopio (.zip)'),
            t(
              'Kaikki treenit, reitit (.gpx), asetukset, ohjelma, punnitukset, askeleet, uni ja yöarvot sekä tallennetut ohjelmat '
              'yhdessä zip-tiedostossa. Sisältää terveystietoja: säilytä ja jaa harkiten.',
            ),
            _export,
          ),
          tile(
            Icons.unarchive_outlined,
            greenText(context),
            t('Palauta varmuuskopiosta (.zip)'),
            t('Tuo treenit zipistä. Olemassa olevia päiviä ei ylikirjoiteta.'),
            _importZip,
          ),
          SectionLabel(t('Vie')),
          tile(
            Icons.table_chart_outlined,
            yellowText(context),
            t('Vie luettavaksi tai taulukkoon (CSV)'),
            t('Valitse, mitä jaetaan ja miltä ajalta. Käyttöliittymän kielellä; ei varmuuskopio.'),
            _exportCsv,
          ),
          tile(
            Icons.science_outlined,
            yellowText(context),
            t('FitNotes (.fitnotes) – kokeellinen'),
            t('Jos haluat palata FitNotesiin. Palautetaan FitNotesin varmuuskopiotoiminnolla.'),
            _exportFitnotes,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.sync, size: 16, color: greenText(context)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  t(
                    'Synkattu kansio (Nextcloud, Seafile…) on jo itsessään varmuuskopio: tiedostot ovat '
                    'tavallisia .md-tiedostoja.',
                  ),
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Päivämäärä ei katkea väliviivoista (2026-10-01): sananliittäjä viivojen ympärille.
String _noBreak(String d) => d.replaceAll('-', '\u2060-\u2060');

/// Esikatselun liikuntarivi: kerrat ja yhteismatka. Ilman matkaa vain kerrat (yötesti 19.12.: "1 · 0 km" kävelylle,
/// jolle ei ollut kirjattu matkaa).
String _cardioSummary(ImportResult r) {
  final n = r.workouts.where((w) => w.activity != null).length;
  final km = (r.workouts.fold<double>(0, (a, w) => a + (w.distanceKm ?? 0)) * 10).round() / 10;
  return km > 0 ? '$n · ${fmtNum(km)} km' : '$n';
}
