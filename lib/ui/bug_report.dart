import 'dart:async';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app_info.dart';
import '../app_state.dart';
import '../body.dart';
import '../daily_steps.dart';
import '../heart_rate.dart' show hr;
import '../l10n.dart';
import '../maps/map_store.dart';
import '../models.dart' show isoDate;
import 'widgets.dart';
import '../picker_guard.dart';
import '../temp_cleanup.dart';
import 'landscape.dart';
import '../theme.dart';

/// ☰ → Ilmoita ongelmasta: ongelman tyyppi, kuvaus ja liitteet (treenitiedostot, asetukset, kuvakaappaukset).
/// Androidilla avautuu sähköpostisovellus valmiilla vastaanottajalla, aiheella ja liitteillä; muualla jakovalikko.
class BugReportScreen extends StatefulWidget {
  /// Valmiiksi valittu ongelmatyyppi ja liitteet (nimi, polku), esim. lukukelvottomat treenitiedostot.
  final String? type;
  final List<(String, String)> attach;
  final String? description;
  const BugReportScreen({super.key, this.type, this.attach = const [], this.description});
  @override
  State<BugReportScreen> createState() => _BugReportScreenState();
}

bool _isImage(String name) => RegExp(r'\.(png|jpe?g|webp|gif)$', caseSensitive: false).hasMatch(name);

/// Liitteet lähetettäväksi kansioon [dir]: [zip] = muut kuin kuvat yhdeksi zip-tiedostoksi (ensimmäisenä),
/// kuvakaappaukset erikseen. Palauttaa polut.
Future<List<String>> reportAttachments(List<(String, String)> files, Directory dir, {required bool zip}) async {
  final paths = <String>[];
  final archive = Archive();
  for (final (name, path) in files) {
    if (zip && !_isImage(name)) {
      archive.addFile(ArchiveFile.bytes(name, await File(path).readAsBytes()));
      continue;
    }
    final target = File(p.join(dir.path, name));
    await File(path).copy(target.path);
    paths.add(target.path);
  }
  if (zip && archive.isNotEmpty) {
    final z = File(p.join(dir.path, 'gievra-liitteet-${isoDate(DateTime.now())}.zip'));
    await z.writeAsBytes(ZipEncoder().encodeBytes(archive));
    paths.insert(0, z.path);
  }
  return paths;
}

class _Attachment {
  final String name;
  final String path; // tiedosto levyllä (kopioidaan välimuistiin lähetettäessä)
  bool on;
  final String? warning; // arkaluonteinen (punnitukset, GPS-reitti): varoitus ja oletuksena pois
  _Attachment(this.name, this.path, {this.on = true, this.warning});
}

/// Treenitiedoston terveystiedot: syke (keskisyke, maksimi, käyrä, lähde) ja kalorit.
const reportHrKeys = {
  'kcal', 'kcal_source', 'hr_avg', 'hr_max', 'hr_source', 'hr_series', //
  'belt_hr_avg', 'belt_hr_max', 'belt_kcal', 'belt_kcal_source', 'belt_series',
};

/// Asetusten henkilötiedot sykevyön kalorilaskentaan: syntymävuosi, sukupuoli, oma maksimisyke, palautumisraja
/// (sykkeen mukainen tauko) ja kalorien oma korjaus.
const reportProfileKeys = {'birth_year', 'sex', 'max_hr', 'hr_recovery', 'kcal_adjust'};

/// Erottaa tiedoston otsakeriveistä [keys]-avaimet: (loput, erotetut rivit). Erotettuja ei ole = tyhjä.
(String, String) splitReportLines(String text, Set<String> keys) {
  final keep = <String>[], taken = <String>[];
  for (final l in text.split('\n')) {
    final m = RegExp(r'^([a-z_]+):').firstMatch(l);
    (m != null && keys.contains(m.group(1)) ? taken : keep).add(l);
  }
  return (keep.join('\n'), taken.isEmpty ? '' : '${taken.join('\n')}\n');
}

Directory? _splitDir;

/// Liite ilman terveystietoja (valittuna) ja terveystiedot omana liitteenään (oletuksena pois, varoituksen kera).
/// Ilman terveystietoja tiedosto liitetään sellaisenaan.
Future<List<(String, String, bool, String?)>> _splitAttachment(
  String name,
  String path,
  bool on,
  Set<String> keys,
  String personalName,
  String warning,
) async {
  final (rest, personal) = splitReportLines(await File(path).readAsString(), keys);
  if (personal.isEmpty) return [(name, path, on, null)];
  final dir = _splitDir ??= await Directory.systemTemp.createTemp('gievra-raportti');
  final a = File(p.join(dir.path, name)), b = File(p.join(dir.path, personalName));
  await a.writeAsString(rest);
  await b.writeAsString(personal);
  return [(name, a.path, on, null), (personalName, b.path, false, warning)];
}

/// Vikailmoituksen oletusliitteet (nimi, polku, valittuna, varoitus): kolme viimeisintä treeniä, niiden GPS-reitit
/// (oletuksena pois, varoituksen kera), asetukset ja ohjelma sekä punnitukset (oletuksena pois). Sykevyön ja
/// kalorien tiedot sekä syntymävuosi, sukupuoli ja omat syke- ja kaloriasetukset ovat omina liitteinään, oletuksena pois.
Future<List<(String, String, bool, String?)>> defaultReportAttachments() async {
  final root = (await store.rootDir()).path;
  final out = await workoutAttachments(0, 3, on: true);
  for (final n in ['asetukset.md', 'ohjelma.md']) {
    final f = File(p.join(root, n));
    if (!await f.exists()) continue;
    if (n == 'asetukset.md') {
      out.addAll(
        await _splitAttachment(
          n,
          f.path,
          true,
          reportProfileKeys,
          'asetukset-henkilotiedot.md',
          t(
            '⚠ Sisältää syntymävuotesi, sukupuolesi sekä omat syke- ja kaloriasetuksesi. Lähetä vain, jos ongelma liittyy sykkeeseen tai kaloreihin.',
          ),
        ),
      );
    } else {
      out.add((n, f.path, true, null));
    }
  }
  // Punnitukset ovat terveystietoa: mukana valittavana, mutta oletuksena pois ja varoituksen kera.
  final body = File(p.join(root, bodyFileName));
  if (await body.exists()) {
    out.add((
      bodyFileName,
      body.path,
      false,
      t('⚠ Sisältää punnituksesi ja pituutesi (terveystietoa). Lähetä vain, jos ongelma liittyy painoon.'),
    ));
  }
  // Päivän askeleet: terveystietoa, valittavana mutta oletuksena pois.
  final steps = File(p.join(root, stepsFileName));
  if (await steps.exists()) {
    out.add((
      stepsFileName,
      steps.path,
      false,
      t('⚠ Sisältää päivittäiset askeleesi (terveystietoa). Lähetä vain, jos ongelma liittyy askeliin.'),
    ));
  }
  return out;
}

/// Treenitiedostot uusimmasta alkaen: [skip] ohitetaan, [take] seuraavaa. GPS-reitti aina oletuksena pois.
Future<List<(String, String, bool, String?)>> workoutAttachments(int skip, int take, {required bool on}) async {
  final root = (await store.rootDir()).path;
  final out = <(String, String, bool, String?)>[];
  final recent = [...store.workouts]..sort((a, b) => b.date.compareTo(a.date));
  for (final w in recent.skip(skip).take(take)) {
    final rel = workoutPath(w.date, w.session);
    final f = File(p.join(root, rel));
    if (await f.exists()) {
      final name = p.basename(rel);
      out.addAll(
        await _splitAttachment(
          name,
          f.path,
          on,
          reportHrKeys,
          '${p.basenameWithoutExtension(name)}-syke.md',
          t(
            '⚠ Sisältää treenin sykkeet ja kalorit (terveystietoa). Lähetä vain, jos ongelma liittyy sykkeeseen tai kaloreihin.',
          ),
        ),
      );
    }
    // GPS-reitti näyttää, missä liikuit: mukana valittavana, oletuksena pois ja varoituksen kera.
    if (w.route != null) {
      final g = File(p.join(root, routeRel(w)));
      if (await g.exists()) out.add((w.route!, g.path, false, _gpxWarning));
    }
  }
  return out;
}

String get _gpxWarning => t(
  '⚠ Sisältää GPS-reitin: se näyttää, missä liikuit (esim. kodin lähellä). Lähetä vain, jos ongelma liittyy '
  'reittiin, matkaan tai GPS:ään.',
);

class _BugReportScreenState extends State<BugReportScreen> {
  static const _channel = MethodChannel('fi.somby.gievra/email');
  String _type = 'save';
  final _desc = TextEditingController();

  @override
  void dispose() {
    _desc.dispose();
    // Valitut liitteet (valitsimen kopiot) pois, kun näkymä suljetaan; lähetys on jo kopioinut ne reports/-kansioon.
    unawaited(releasePickedFiles());
    super.dispose();
  }

  final _files = <_Attachment>[];

  /// Useampi tiedosto yhtenä zip-liitteenä (kuvakaappaukset erikseen, jotta ne näkyvät viestissä).
  bool _zip = true;
  int get _zippable => _files.where((a) => a.on && !_isImage(a.name)).length;
  bool _busy = false;
  int _shown = 3; // näytettyjä treenejä (uusimmasta alkaen)

  List<(String, String, String)> get _types => [
    ('save', '💾', t('Treeni ei tallennu tai katoaa')),
    ('import', '📥', t('Tuonti ei onnistu')),
    ('export', '📤', t('Vienti tai varmuuskopio ei onnistu')),
    ('program', '📋', t('Ohjelma tai ehdotus näyttää väärältä')),
    ('crash', '💥', t('Sovellus kaatuu tai jumittuu')),
    ('gps', '📍', t('GPS, kartat tai korkeustiedot')),
    ('health', '⌚', t('Health Connect -tuonti')),
    ('hr', '❤️', t('Sykevyö tai syke')),
    ('steps', '👣', t('Askeleet')),
    ('ui', '🎨', t('Ulkoasu, teksti tai näkymä')),
    ('lang', '🌐', t('Käännösvirhe tai väärä kieli')),
    ('other', '💬', t('Muu ongelma tai ehdotus')),
  ];

  /// Mitä kuhunkin ongelmaan kannattaa liittää ja kertoa.
  String? get _hint => switch (_type) {
    'save' => t('Tuoreimmat treenitiedostot ovat mukana. Kerro, minkä päivän treeni katosi tai jäi tallentumatta.'),
    'import' => t(
      'Liitä tiedosto, jonka tuonti epäonnistui (Lisää tiedosto), jos siinä ei ole mitään, mitä et halua jakaa. '
      'Kerro, mistä sovelluksesta se on.',
    ),
    'export' => t('Kerro, minne yritit viedä (kansio, jakaminen) ja mikä virheilmoitus tuli. Kuvakaappaus auttaa.'),
    'program' => t('Ohjelma ja asetukset ovat mukana. Kerro, mikä ehdotus näytti väärältä ja mitä odotit.'),
    'crash' => t('Kerro, mitä teit juuri ennen ja toistuuko ongelma. Kuvakaappaus auttaa, jos sovellus jumittuu.'),
    'gps' => t(
      'Jos ongelma koskee reittiä tai matkaa, valitse lenkin GPS-reitti (.gpx) alta. Ladattujen karttojen ja '
      'korkeustietojen määrä on mukana automaattisesti, alueiden nimet eivät.',
    ),
    'health' => t('Kerro, mikä sovellus tai kello tallentaa tiedot Health Connectiin ja mitä jäi tuomatta.'),
    'lang' => t('Kirjoita väärä teksti ja oikea muoto. Lisää kuvakaappaus näkymästä.'),
    'hr' => t(
      'Kerro vyön malli ja mitä tapahtui (yhteys, lukemat, palautus sykkeen mukaan). Valitse alta treenin '
      'sykkeet (-syke.md), jos ongelma koskee lukemia.',
    ),
    'steps' => t(
      'Kerro, minkä päivän askeleet näyttivät väärältä ja mikä sovellus tai sormus ne tallentaa. Valitse alta askeleet.',
    ),
    'ui' => t('Kuvakaappaus auttaa eniten. Tekstikoko, teema ja näytön koko ovat mukana automaattisesti.'),
    _ => null,
  };

  static const _fileTypes = ['.md', '.gpx', '.gmd', '.fitnotes', '.zip', '.csv', '.txt'];

  @override
  void initState() {
    super.initState();
    // Valitut liitteet ovat valitsimen kopioita: muu tuonti ei saa poistaa niitä ennen lähetystä (yötesti 20.12.).
    holdPickedFiles();
    if (widget.type != null) _type = widget.type!;
    if (widget.description != null) _desc.text = widget.description!;
    for (final (name, path) in widget.attach) {
      _files.add(_Attachment(name, path));
    }
    _addDefaults();
  }

  Future<void> _addDefaults() async {
    for (final (name, path, on, warning) in await defaultReportAttachments()) {
      if (_files.any((a) => a.name == name)) continue;
      _files.add(_Attachment(name, path, on: on, warning: warning));
    }
    if (mounted) setState(() {});
  }

  /// Näytä lisää: seuraavat 10 vanhempaa treeniä listaan valitsemattomina.
  Future<void> _more() async {
    final more = await workoutAttachments(_shown, 10, on: false);
    _shown += 10;
    // Uudet treenit treenilistan jatkoksi (ennen asetuksia ja ohjelmaa).
    var at = _files.lastIndexWhere((a) => a.name.endsWith('.gpx') || RegExp(r'^\d{4}-').hasMatch(a.name)) + 1;
    for (final (name, path, on, warning) in more) {
      if (_files.any((a) => a.path == path)) continue;
      _files.insert(at++, _Attachment(name, path, on: on, warning: warning));
    }
    if (mounted) setState(() {});
  }

  Future<void> _pick({required bool images}) async {
    final picked =
        (await pickOnce(
          () => FilePicker.pickFiles(
            dialogTitle: images ? t('Valitse kuvakaappaukset') : t('Valitse tiedostot'),
            type: images ? FileType.image : FileType.any,
          ),
        ) ??
        const []);
    for (final f in picked) {
      final path = f.path;
      if (path == null) continue;
      final lower = f.name.toLowerCase();
      if (!images && !_fileTypes.any(lower.endsWith)) continue;
      _files.add(_Attachment(f.name, path, on: true, warning: lower.endsWith('.gpx') ? _gpxWarning : null));
    }
    setState(() {});
  }

  /// Diagnostiikka käyttäjän kielellä (käyttäjä näkee sen sähköpostissaan): versio, laite, kieliasetukset, näyttö ja
  /// kartat. Ei sijaintia eikä alueiden nimiä. Asetusarvot (liikenimet, tila, teema) ovat koodeja kaikilla kielillä.
  Future<String> _diagnostics(MediaQueryData mq) async {
    final info = await PackageInfo.fromPlatform();
    String device = '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
    if (Platform.isAndroid) {
      try {
        device = await _channel.invokeMethod<String>('device') ?? device;
      } catch (_) {}
    }
    String yesNo(bool b) => b ? t('kyllä') : t('ei');
    var maps = '';
    try {
      final files = await MapStore.instance.installedFiles();
      final mb = files.fold<int>(0, (a, f) => a + f.$2) / 1e6;
      final elev = files.where((f) => f.$1.endsWith('.elev')).length;
      maps = t('karttatiedostoja {0}, korkeustiedostoja {1}, yht. {2} Mt', [files.length - elev, elev, mb.round()]);
    } catch (_) {}
    return [
      '${AppInfo.name} ${info.version} (${info.buildNumber})',
      device,
      t('Kieli: {0} · liikenimet {1} · vammaohjeet {2}', [uiLang, settings.moveNames, settings.healthLang]),
      t('Näyttö: {0}×{1} dp, tekstikoko {2} % · teema {3}', [
        mq.size.width.round(),
        mq.size.height.round(),
        (mq.textScaler.scale(14) / 14 * 100).round(),
        settings.themeMode.name,
      ]),
      t('Treenejä {0} · tila {1} · kansio {2} · Health Connect {3} · sykevyö {4}', [
        store.workouts.length,
        settings.trainMode,
        settings.folder == null ? t('oletus') : t('oma kansio'),
        settings.hcImport ? t('päällä') : t('pois'),
        yesNo(hr.address != null),
      ]),
      t('Askeleet {0} · palautusajastin {1} · ilmoitus {2}', [
        yesNo(settings.dailySteps),
        yesNo(settings.restTimer),
        yesNo(settings.ongoingNote),
      ]),
      if (maps.isNotEmpty) t('{0} · korkeus karttojen kanssa {1}', [maps, yesNo(settings.elevWithMaps)]),
    ].join('\n');
  }

  Future<void> _send() async {
    final mq = MediaQuery.of(context);
    setState(() => _busy = true);
    try {
      final type = _types.firstWhere((x) => x.$1 == _type);
      // Liitteet välimuistin reports/-kansioon (Androidin FileProvider jakaa vain sen).
      final dir = Directory(p.join((await getTemporaryDirectory()).path, 'reports'));
      if (await dir.exists()) await dir.delete(recursive: true);
      await dir.create(recursive: true);
      final paths = await reportAttachments(
        [for (final a in _files.where((a) => a.on)) (a.name, a.path)],
        dir,
        zip: _zip && _zippable >= 2,
      );
      // Viesti käyttäjän kielellä; tyyppikoodi [save] ym. pysyy samana kaikilla kielillä.
      // Versio myös otsikkoon: näkyy postilaatikossa avaamatta viestiä.
      final subject = 'Gievra ${(await PackageInfo.fromPlatform()).version}: ${type.$3}';
      final body = [
        t('Ongelma: {0} [{1}]', [type.$3, type.$1]),
        '',
        _desc.text.trim().isEmpty ? t('(ei kuvausta)') : _desc.text.trim(),
        '',
        '---',
        await _diagnostics(mq),
        if (paths.isNotEmpty) t('Liitteet: {0}', [paths.map(p.basename).join(', ')]),
      ].join('\n');
      if (Platform.isAndroid) {
        await _channel.invokeMethod('send', {
          'to': AppInfo.feedbackEmail,
          'subject': subject,
          'body': body,
          'paths': paths,
        });
      } else {
        await pickOnce(
          () => SharePlus.instance.share(
            ShareParams(
              text: '${AppInfo.feedbackEmail}\n\n$body',
              subject: subject,
              files: [for (final x in paths) XFile(x)],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('Virhe: {0}', [errorText(e)]))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _fileTile(_Attachment a, ColorScheme cs) => CheckboxListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    value: a.on,
    onChanged: (v) => setState(() => a.on = v ?? false),
    title: WordFit(a.name),
    subtitle: a.warning == null ? null : Text(a.warning!, style: TextStyle(fontSize: 12, color: cs.error)),
    secondary: Icon(
      a.name.toLowerCase().endsWith('.md')
          ? Icons.description_outlined
          : a.name.toLowerCase().endsWith('.gpx')
          ? Icons.route_outlined
          : Icons.image_outlined,
      size: 20,
    ),
  );

  Widget _group(String title, List<Widget> children, ColorScheme cs) => Card(
    margin: const EdgeInsets.only(top: 10),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: .4, color: cs.onSurfaceVariant),
          ),
          ...children,
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sub = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
    // Liitteet ryhmittäin (ulkoasun kohennus 16.11.): treenit, asetukset ja ohjelma, terveystiedot (oletuksena pois)
    // ja omat lisäykset. Näkyy heti, mitä lähtee.
    bool isWorkout(_Attachment a) => RegExp(r'^\d{4}-').hasMatch(a.name) || a.name.endsWith('.gpx');
    final health = _files.where((a) => a.warning != null).toList();
    final workouts = _files.where((a) => a.warning == null && isWorkout(a)).toList();
    final setup = _files
        .where((a) => a.warning == null && (a.name == 'asetukset.md' || a.name == 'ohjelma.md'))
        .toList();
    final own = _files.where((a) => !health.contains(a) && !workouts.contains(a) && !setup.contains(a)).toList();
    final chosen = _files.where((a) => a.on).length;
    return Scaffold(
      appBar: LandscapeBar(title: BarTitle(Text(t('Ilmoita ongelmasta')))),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('Mukana: {0} liitettä ja laitetiedot. Näet kaiken sähköpostissa ennen lähetystä.', [chosen]),
                textAlign: TextAlign.center,
                style: sub,
              ),
              const SizedBox(height: 6),
              FilledButton.icon(
                key: const ValueKey('reportSend'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                onPressed: _busy ? null : _send,
                icon: const Icon(Icons.send),
                label: Text(t('Avaa sähköposti ja lähetä')),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          SectionLabel(t('Mikä ei toimi?')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (id, icon, label) in _types)
                ChoiceChip(
                  key: ValueKey('reportType_$id'),
                  // Ilman valintamerkkiä: pitkä teksti ei katkea (Samsung 16.11.: "…disappea").
                  showCheckmark: false,
                  // Siru näyttää oletuksena yhden rivin: pitkä nimi katkesi jo tekstikoolla 1,3.
                  label: Text('$icon  $label', maxLines: 4, softWrap: true),
                  selected: _type == id,
                  onSelected: (_) => setState(() => _type = id),
                ),
            ],
          ),
          if (_hint != null)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: cs.surfaceContainer, borderRadius: BorderRadius.circular(12)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lightbulb_outline, size: 18, color: redText(context)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_hint!, style: const TextStyle(fontSize: 13))),
                ],
              ),
            ),
          SectionLabel(t('Mitä tapahtui?')),
          TextField(
            controller: _desc,
            minLines: 3,
            maxLines: 8,
            decoration: InputDecoration(
              hintText: t('Esim. mitä teit, mitä odotit ja mitä tapahtui. Toistuuko ongelma?'),
              helperText: t('Voit kirjoittaa suomeksi, saameksi tai englanniksi.'),
              helperMaxLines: linesFor(context, 1),
              filled: true,
              fillColor: cs.surfaceContainer,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          SectionLabel(t('Liitteet')),
          Text(
            t(
              'Treenitiedostot auttavat selvittämään tallennus-, tuonti- ja vientiongelmia. Ne sisältävät '
              'treenisi ja muistiinpanosi: poista rasti, jos et halua lähettää jotain.',
            ),
            style: sub,
          ),
          if (workouts.isNotEmpty)
            _group(t('TREENIT'), [
              for (final a in workouts) _fileTile(a, cs),
              if (store.workouts.length > _shown)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _more,
                    icon: const Icon(Icons.expand_more, size: 18),
                    label: Text(t('Näytä vanhempia treenejä ({0} lisää)', [store.workouts.length - _shown])),
                  ),
                ),
            ], cs),
          if (setup.isNotEmpty) _group(t('ASETUKSET JA OHJELMA'), [for (final a in setup) _fileTile(a, cs)], cs),
          if (health.isNotEmpty)
            _group(t('TERVEYSTIEDOT (OLETUKSENA POIS)'), [for (final a in health) _fileTile(a, cs)], cs),
          if (own.isNotEmpty) _group(t('OMAT LISÄYKSET'), [for (final a in own) _fileTile(a, cs)], cs),
          if (_zippable >= 2)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _zip,
              onChanged: (v) => setState(() => _zip = v ?? false),
              title: WordFit(t('Lähetä tiedostot yhtenä zip-liitteenä')),
              subtitle: WordFit(
                t('{0} tiedostoa yhteen liitteeseen; kuvakaappaukset erikseen.', [_zippable]),
                style: sub,
              ),
              secondary: const Icon(Icons.folder_zip_outlined, size: 20),
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: () => _pick(images: false),
                icon: const Icon(Icons.note_add_outlined, size: 18),
                label: Text(t('Lisää tiedosto')),
              ),
              OutlinedButton.icon(
                onPressed: () => _pick(images: true),
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: Text(t('Lisää kuvakaappaus')),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            t(
              'Ota kuvakaappaus ongelmasta (yleensä virta- ja äänenvoimakkuus alas -näppäimet yhtä aikaa) '
              'ja lisää se tästä.',
            ),
            style: sub,
          ),
          const SizedBox(height: 12),
          Text(
            t(
              'Viesti lähtee omasta sähköpostistasi osoitteeseen {0}. Mukana on myös sovelluksen versio, puhelimen '
              'malli ja Android-versio, kieli- ja näyttöasetukset sekä ladattujen karttojen määrä (ei sijaintia). '
              'Näet kaiken sähköpostissa, eikä mitään lähetetä ennen kuin painat siellä Lähetä.',
              [AppInfo.feedbackEmail],
            ),
            style: sub,
          ),
        ],
      ),
    );
  }
}
