import '../sleep.dart' show sleepData;

import 'dart:io';

import 'choice_cards.dart';
import 'maps_screen.dart';
import 'places_screen.dart';
import 'licenses_screen.dart';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_info.dart';
import '../app_state.dart';
import '../health.dart' show HealthConnect;
import 'health_import.dart' show HealthImportButton;
import '../auto_backup.dart';
import '../rest.dart';
import '../models.dart';
import '../theme.dart';
import 'bug_report.dart';
import 'import_export.dart';
import '../injuries.dart' show knownInjuries;
import 'injury_screen.dart';
import 'intro.dart';
import 'program_screen.dart';
import 'body_screen.dart';
import 'widgets.dart';
import 'plate_sheet.dart';
import 'steps_ui.dart' show stepsSupported, StepsHistoryTile;
import '../daily_steps.dart';
import 'whats_new_dialog.dart';
import 'battery_ui.dart';
import '../battery.dart';
import '../whats_new.dart';
import '../l10n.dart';
import '../heart_rate.dart' show hr;
import 'hr_ui.dart';
import 'home_settings.dart';
import '../maps/elevation.dart' show copernicusAttribution;
import '../picker_guard.dart';
import 'landscape.dart';

Future<void> _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

// Samat Futuret joka rakennuksella: muuten versio ja kansiopolku vilkkuvat tyhjinä jokaisen asetusmuutoksen jälkeen.
final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();
String? _rootKey;
Future<Directory>? _root;
Future<Directory> _rootDir() {
  if (_root == null || _rootKey != settings.folder) {
    _rootKey = settings.folder;
    _root = store.rootDir();
  }
  return _root!;
}

/// Ryhmän pieni otsikko.
Widget _cap(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.fromLTRB(18, 10, 18, 2),
  child: Text(
    text,
    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurfaceVariant),
  ),
);

/// Pieni "Käytössä"-merkki valikossa (vammatila, tauko).
class ActiveBadge extends StatelessWidget {
  const ActiveBadge({super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(color: Sami.yellow.withValues(alpha: .2), borderRadius: BorderRadius.circular(10)),
    child: Text(
      t('Käytössä'),
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: yellowText(context)),
    ),
  );
}

/// Kartat vain, kun liikunta on käytössä (käyttäjä 18.11.). Liikuntapaikat näkyy aina (käyttäjä 26.12.), ja sen
/// yläpalkista pääsee karttoihin, jotta ladatut voi poistaa myös pelkällä salilla.
bool mapsInMenu(String trainMode) => trainMode != 'gym';

/// Alapalkin Lisää-välilehti (malli A, käyttäjä 26.12.): Liikuntapaikat-kartta isona korttina, neljä ruutua ja lyhyt lista.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  // Otsikko kuuntelee myös asetuksia: kielen vaihdon jälkeen otsikko jäi edelliselle kielelle (tarkistus 17.11.:
  // "Lisää" englanninkielisessä näkymässä).
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([settings, store]),
    builder: (context, _) {
      final cs = Theme.of(context).colorScheme;
      final sub = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
      void push({required WidgetBuilder builder}) => Navigator.of(context).push(MaterialPageRoute(builder: builder));
      final injuries = knownInjuries(settings.injuries).length;
      final pause = settings.activePause;
      // Kartat eivät ole selainversiossa.
      final places = !isDemo && defaultTargetPlatform == TargetPlatform.android;
      final maps = places && mapsInMenu(settings.trainMode);
      final tiles = [
        _MoreTile(
          tone: redText(context),
          icon: Icons.healing,
          title: t('Vammatila'),
          subtitle: switch (injuries) {
            0 => t('Kipu tai vamma'),
            1 => t('1 alue valittuna'),
            _ => t('{0} aluetta valittuna', [injuries]),
          },
          active: injuries > 0,
          onTap: () => push(builder: (_) => InjuryScreen(initial: settings.injuries)),
        ),
        _MoreTile(
          tone: blueText(context),
          icon: pause == null ? Icons.bedtime_outlined : Icons.play_circle_outline,
          title: pause == null ? t('Tauko') : t('Lopeta tauko'),
          subtitle: pause == null
              ? t('Sairas tai loma')
              : pause.injury
              ? t('Vammatauolla')
              : pause.sick
              ? t('Sairauslomalla')
              : t('Lomalla'),
          active: pause != null,
          onTap: () => pause == null ? showPauseDialog(context) : stopPause(context),
        ),
        if (maps)
          _MoreTile(
            tone: greenText(context),
            icon: Icons.map_outlined,
            title: t('Kartat'),
            subtitle: t('Lataa ja hallitse'),
            onTap: () => push(builder: (_) => const MapsScreen()),
          ),
        // Ohjelmapohjan (.gmd) tuonti: Tuo tiedosto, sekä Ohjelma ja tavoitteet. Ei selainversiossa.
        if (!isDemo)
          _MoreTile(
            tone: yellowText(context),
            icon: Icons.import_export,
            title: t('Varmuuskopio'),
            subtitle: t('Tuonti ja vienti'),
            onTap: () => push(builder: (_) => const ImportExportScreen()),
          ),
      ];
      final perRow = bigText(context) ? 1 : 2;
      Widget row(IconData icon, Color tone, String title, VoidCallback onTap, {String? subtitle, Key? key}) => ListTile(
        key: key,
        leading: IconTile(icon, tone, size: 38),
        title: WordFit(title),
        subtitle: subtitle == null ? null : WordFit(subtitle, style: sub),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      );
      return Scaffold(
        appBar: LandscapeBar(bell: true, title: BarTitle(Text(isSami ? 'Eanet' : (isEnglish ? 'More' : 'Lisää')))),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            const SizedBox(height: 14),
            if (places) ...[
              _PlacesCard(onTap: () => push(builder: (_) => const PlacesScreen())),
              const SizedBox(height: 10),
            ],
            for (var i = 0; i < tiles.length; i += perRow) ...[
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: tiles[i]),
                    // Pariton viimeinen koko leveydelle.
                    if (perRow == 2 && i + 1 < tiles.length) ...[
                      const SizedBox(width: 10),
                      Expanded(child: tiles[i + 1]),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  row(
                    Icons.settings_outlined,
                    cs.onSurfaceVariant,
                    t('Asetukset'),
                    () => push(builder: (_) => const SettingsScreen()),
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  // Ongelmailmoitus suoraan Lisää-välilehdellä (luonnos valilehdet).
                  row(
                    Icons.bug_report_outlined,
                    redText(context),
                    t('Ilmoita ongelmasta'),
                    () => push(builder: (_) => const BugReportScreen()),
                    key: const ValueKey('moreReport'),
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  FutureBuilder(
                    future: _packageInfo,
                    builder: (context, snap) => row(
                      Icons.info_outline,
                      blueText(context),
                      t('Tietoa, palaute ja tuki'),
                      () => push(builder: (_) => const AboutScreen()),
                      subtitle: snap.hasData ? t('Versio {0}', [snap.data!.version]) : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            // Vapaaehtoinen tuki alimpana omana korttinaan (käyttäjä 16.11. ja 26.12.).
            Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              color: Sami.yellow.withValues(alpha: .12),
              child: ListTile(
                key: const ValueKey('moreCoffee'),
                leading: const Text('☕', style: TextStyle(fontSize: 22)),
                title: WordFit(t('Tarjoa kahvit')),
                subtitle: WordFit(t('Vapaaehtoinen tuki kehitykselle'), style: sub),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => _open(AppInfo.coffee),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Lisää-välilehden ruutu: kuvake, otsikko ja lyhyt selite; [active] = "Käytössä"-merkki.
class _MoreTile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final bool active;
  final Color tone;
  final VoidCallback onTap;
  const _MoreTile({
    required this.tone,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [IconTile(icon, tone, size: 38), if (active) const ActiveBadge()],
                  ),
                  const SizedBox(height: 8),
                  WordFit(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Liikuntapaikat-kortti: pieni piirretty kartta ja nimi.
class _PlacesCard extends StatelessWidget {
  final VoidCallback onTap;
  const _PlacesCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('morePlaces'),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeSemantics(
              child: SizedBox(
                height: 96,
                child: CustomPaint(painter: _MiniMapPainter(Theme.of(context).brightness == Brightness.dark)),
              ),
            ),
            ListTile(
              title: WordFit(t('Liikuntapaikat'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              subtitle: WordFit(
                t('Salit, kentät, rannat ja laavut lähellä'),
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              trailing: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }
}

/// Koristekartta: maa, vesi, tiet ja kolme merkkiä. Ei oikea kartta, joten toimii ilman ladattuja karttoja.
class _MiniMapPainter extends CustomPainter {
  final bool dark;
  const _MiniMapPainter(this.dark);

  @override
  void paint(Canvas canvas, Size s) {
    canvas.clipRect(Offset.zero & s);
    canvas.drawRect(Offset.zero & s, Paint()..color = dark ? const Color(0xFF1F3327) : const Color(0xFFDDEBDD));
    final water = Path()
      ..moveTo(s.width * .66, 0)
      ..quadraticBezierTo(s.width * .56, s.height * .5, s.width * .76, s.height)
      ..lineTo(s.width, s.height)
      ..lineTo(s.width, 0)
      ..close();
    canvas.drawPath(water, Paint()..color = dark ? const Color(0xFF1D3350) : const Color(0xFFBFD6F0));
    final road = Paint()
      ..color = dark ? const Color(0xFF5B6B60) : Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    canvas.drawPath(
      Path()
        ..moveTo(0, s.height * .72)
        ..quadraticBezierTo(s.width * .34, s.height * .2, s.width * .66, s.height * .86),
      road,
    );
    canvas.drawLine(Offset(s.width * .24, 0), Offset(s.width * .36, s.height), road);
    void pin(double x, double y, Color c, IconData icon) {
      final at = Offset(s.width * x, s.height * y);
      canvas.drawCircle(at, 15, Paint()..color = Colors.white);
      canvas.drawCircle(at, 13, Paint()..color = c);
      final text = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: 16, color: Colors.white),
        ),
      )..layout();
      text.paint(canvas, at - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }

    pin(.2, .4, Sami.red, Icons.fitness_center);
    pin(.5, .36, Sami.green, Icons.hiking);
    pin(.8, .56, Sami.blue, Icons.pool);
  }

  @override
  bool shouldRepaint(_MiniMapPainter old) => old.dark != dark;
}

enum SettingsGroup { general, home, training, rest, body, storage }

/// Asetukset omana näkymänään: ryhmät, joista kukin avaa oman sivun.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  /// Haettavat asetukset ryhmittäin (otsikot käännettyinä haun hetkellä; käyttäjä 16.11.: haku asetuksiin).
  static List<(SettingsGroup, String)> get searchIndex => [
    for (final k in ['Kieli · Giella', 'Teema', 'Tekstin koko', 'Liikkeiden nimet', 'Vammatilan ohjeet ja liikevinkit'])
      (SettingsGroup.general, k),
    for (final k in ['Omat tavoitteet', 'Kortit', 'Juoksun matkaryhmät', 'Kehonpaino', 'Unen lähde'])
      (SettingsGroup.home, k),
    for (final k in [
      'Mitä treenaat?',
      'Painon lisäys (kg)',
      'Levyt ja tanko',
      'Lämmittelylaitteet',
      'Painoehdotus',
      'Vinkit ja edistyminen',
    ])
      (SettingsGroup.training, k),
    for (final k in ['Palautusajastin', 'Ilmoitusääni', 'Ilmoitus käynnissä olevasta treenistä'])
      (SettingsGroup.rest, k),
    for (final k in [
      'Syntymävuosi ja sukupuoli',
      'Kehonpainon seuranta',
      'Paino ja pituus',
      'Sykemittari ja älykello',
      'Sykealueet ja kalorit',
      'Sykevyö',
      'Päivän askeleet',
      'Lisää tehty liikunta Health Connectista',
    ])
      (SettingsGroup.body, k),
    if (!isDemo) (SettingsGroup.storage, 'Treenikansio (.md)'),
  ];

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();

  static String title(SettingsGroup g) => switch (g) {
    SettingsGroup.general => t('Yleiset'),
    SettingsGroup.home => t('Etusivu'),
    SettingsGroup.training => t('Harjoittelu'),
    SettingsGroup.rest => t('Palautusajastin'),
    SettingsGroup.body => t('Keho ja laitteet'),
    SettingsGroup.storage => t('Tallennus'),
  };
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _q = '';

  void _open(SettingsGroup g) => openSettingsGroup(context, g);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sub = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
    final q = _q.trim().toLowerCase();
    final hits = q.isEmpty
        ? const <(SettingsGroup, String)>[]
        : [
            for (final (g, k) in SettingsScreen.searchIndex)
              if (t(k).toLowerCase().contains(q) || SettingsScreen.title(g).toLowerCase().contains(q)) (g, k),
          ];
    final groups = [
      (
        SettingsGroup.general,
        Icons.person_outline, blueText(context),
        // Englanniksi liikkeiden nimet ovat aina englanniksi, eikä valintaa näytetä.
        isEnglish ? t('Kieli, teema') : t('Kieli, teema, liikkeiden nimet'),
      ),
      (SettingsGroup.home, Icons.home_outlined, yellowText(context), t('Omat tavoitteet ja kortit, järjestys')),
      (
        SettingsGroup.training,
        Icons.fitness_center,
        redText(context),
        t('Mitä treenaat, painon lisäys, lämmittely, vinkit ja kevennys'),
      ),
      (SettingsGroup.rest, Icons.timer_outlined, greenText(context), t('Ääni, palautusajat ja ilmoitus')),
      (
        SettingsGroup.body,
        Icons.monitor_heart_outlined,
        redText(context),
        t('Kehonpaino, sykemittari, Health Connect'),
      ),
      // Selainversiossa ei omaa treenikansiota.
      if (!isDemo) (SettingsGroup.storage, Icons.folder_outlined, blueText(context), t('Treenikansio (.md)')),
    ];
    return Scaffold(
      appBar: LandscapeBar(title: BarTitle(Text(t('Asetukset')))),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          // Haku (luonnos tilastot-asetukset): osumat avaavat oikean ryhmän.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              key: const ValueKey('settingsSearch'),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: t('Hae asetuksista…'),
                filled: true,
                fillColor: cs.surfaceContainer,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          if (q.isNotEmpty) ...[
            if (hits.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(t('Ei osumia.'), style: sub),
              ),
            if (hits.isNotEmpty)
              CardGroup(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final (g, k) in hits)
                    for (final (_, icon, tone, _) in groups.where((x) => x.$1 == g))
                      ListTile(
                        leading: IconTile(icon, tone, size: 38),
                        title: WordFit(t(k)),
                        subtitle: WordFit(SettingsScreen.title(g), style: sub),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _open(g),
                      ),
                ],
              ),
          ] else
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final (g, icon, tone, text) in groups)
                    ListTile(
                      leading: IconTile(icon, tone, size: 38),
                      title: WordFit(SettingsScreen.title(g)),
                      subtitle: WordFit(text, style: sub),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _open(g),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Tietoa, palaute ja tuki yhdessä näkymässä (ennen viisi valikon kohtaa).
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sub = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
    void push({required WidgetBuilder builder}) => Navigator.of(context).push(MaterialPageRoute(builder: builder));
    return Scaffold(
      appBar: LandscapeBar(title: BarTitle(Text(t('Tietoa, palaute ja tuki')))),
      body: FutureBuilder(
        future: _packageInfo,
        builder: (context, snap) {
          final version = snap.data?.version ?? '';
          return ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
                child: Row(
                  children: [
                    const AppLogo(size: 56),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const WordFit(AppInfo.fullName, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                          Text(
                            t('Tekijä: {0}', [AppInfo.author]),
                            style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                          ),
                          if (version.isNotEmpty) Text(t('Versio {0}', [version]), style: sub),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              CardGroup(
                margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                children: [
                  ListTile(
                    leading: IconTile(Icons.info_outline, blueText(context), size: 38),
                    title: WordFit(t('Tietoa')),
                    onTap: () => showAbout(context),
                  ),
                  // Uusimman version uudet ominaisuudet uudelleen luettaviksi.
                  if (latestFeatures(AutoBackup.shortVersion(version)).isNotEmpty)
                    ListTile(
                      leading: IconTile(Icons.new_releases_outlined, yellowText(context), size: 38),
                      title: WordFit(t('Uutta tässä versiossa')),
                      onTap: () {
                        final v = AutoBackup.shortVersion(version);
                        showWhatsNew(context, latestFeatures(v), latestFeatures(v).first.version);
                      },
                    ),
                  ListTile(
                    leading: IconTile(Icons.code, cs.onSurfaceVariant, size: 38),
                    title: WordFit(t('Avoin lähdekoodi ja lisenssit')),
                    onTap: () => push(builder: (_) => LicensesScreen(version: version)),
                  ),
                ],
              ),
              CardGroup(
                margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                children: [
                  ListTile(
                    leading: IconTile(Icons.mail_outline, greenText(context), size: 38),
                    title: WordFit(t('Lähetä palautetta')),
                    onTap: () => showFeedback(context),
                  ),
                  if (!isDemo)
                    ListTile(
                      leading: IconTile(Icons.bug_report_outlined, redText(context), size: 38),
                      title: WordFit(t('Ilmoita ongelmasta')),
                      subtitle: WordFit(t('Tallennus, tuonti, vienti… liitteineen'), style: sub),
                      onTap: () => push(builder: (_) => const BugReportScreen()),
                    ),
                ],
              ),
              CardGroup(
                margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                children: [
                  ListTile(
                    leading: IconTile(Icons.favorite_outline, redText(context), size: 38),
                    title: WordFit(t('Osallistu ja tue')),
                    onTap: () => showSupport(context),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Automaattiset varmuuskopiot (backup/): päiväys, versio ja koko; tallenna (esim. Lataukset) tai jaa.
class _AutoBackups extends StatefulWidget {
  @override
  State<_AutoBackups> createState() => _AutoBackupsState();
}

class _AutoBackupsState extends State<_AutoBackups> {
  List<(File, int)> _files = [];

  @override
  void initState() {
    super.initState();
    autoBackup.addListener(_load);
    settings.addListener(_load); // kansion vaihto
    _load();
  }

  @override
  void dispose() {
    autoBackup.removeListener(_load);
    settings.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final out = <(File, int)>[];
    try {
      for (final f in await autoBackup.list()) {
        out.add((f, await f.length()));
      }
    } catch (_) {}
    if (mounted) setState(() => _files = out);
  }

  Future<void> _save(File f) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final uri = await pickOnce(
        () async => FilePicker.saveFile(
          fileName: p.basename(f.path),
          bytes: await f.readAsBytes(),
          mimeType: 'application/zip',
          dialogTitle: t('Tallenna varmuuskopio'),
        ),
      );
      if (uri != null) messenger.showSnackBar(SnackBar(content: Text(t('Varmuuskopio tallennettu.'))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(t('Virhe: {0}', [errorText(e)]))));
    }
  }

  String _title(File f) {
    final parsed = AutoBackup.parseName(p.basename(f.path));
    if (parsed == null) return p.basename(f.path);
    final at = parsed.$1;
    return t('{0} klo {1}', [
      numDate(at, year: true),
      '${at.hour}${isEnglish ? ':' : '.'}${at.minute.toString().padLeft(2, '0')}',
    ]);
  }

  Future<void> _delete(File f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Poistetaanko "{0}"?', [_title(f)])),
        content: Text(t('Poistettua varmuuskopiota ei voi palauttaa.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Peruuta'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('Poista'))),
        ],
      ),
    );
    if (ok == true) await autoBackup.delete(f);
  }

  Future<void> _share(File f) async {
    // Jaetaan väliaikaisen kopion kautta (kuten treenin .md-tiedosto).
    final tmp = File(p.join((await getTemporaryDirectory()).path, p.basename(f.path)));
    await f.copy(tmp.path);
    await pickOnce(
      () => SharePlus.instance.share(
        ShareParams(
          files: [XFile(tmp.path, mimeType: 'application/zip')],
          subject: p.basename(f.path),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sub = TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          // Yhdellä rivillä myös saameksi suurella tekstillä: pienennetään tarvittaessa (ei rivitystä).
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              t('Automaattiset varmuuskopiot'),
              maxLines: 1,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Text(
            t(
              'Tehdään, kun uusi versio käynnistyy ensimmäisen kerran, ennen kuin se muuttaa mitään. Enintään 3; oma '
              'varmuuskopio korvaa ne. Ne ovat treenikansiossa, joten ne poistuvat, jos oletuskansiota käyttävä '
              'sovellus poistetaan: tallenna tärkeä kopio talteen.',
            ),
            style: sub,
          ),
        ),
        if (_files.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(t('Ei vielä automaattisia varmuuskopioita.'), style: sub),
          ),
        for (final (f, size) in _files)
          ListTile(
            leading: IconTile(Icons.folder_zip_outlined, greenText(context), size: 38),
            // Päivä ja kellonaika otsikkona, versio ja koko alarivillä (koko koontinimi rivittyi kolmelle riville).
            // Yhdelle riville (saameksi rivittyi kolmen painikkeen vieressä): pienennetään tarvittaessa.
            title: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(_title(f), maxLines: 1),
            ),
            subtitle: WordFit(() {
              final parsed = AutoBackup.parseName(p.basename(f.path));
              return parsed == null
                  ? fmtBytes(size)
                  : t('ennen {0} · {1}', [AutoBackup.shortVersion(parsed.$2), fmtBytes(size)]);
            }(), style: sub),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: t('Tallenna'),
                  icon: const Icon(Icons.save_alt),
                  onPressed: () => _save(f),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: t('Jaa'),
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () => _share(f),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: t('Poista'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(f),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Avaa asetusryhmän suoraan (esim. Palautuminen-kortin ohjeesta Asetukset → Etusivu, 18.11.).
Future<void> openSettingsGroup(BuildContext context, SettingsGroup g) => Navigator.of(context).push(
  MaterialPageRoute(
    builder: (_) => Scaffold(
      appBar: LandscapeBar(title: BarTitle(Text(SettingsScreen.title(g)))),
      body: ListView(padding: const EdgeInsets.only(top: 8, bottom: 24), children: [_SettingsSection(g)]),
    ),
  ),
);

class _SettingsSection extends StatelessWidget {
  final SettingsGroup group;
  const _SettingsSection(this.group);

  Future<void> _pickFolder(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    // file_picker 13.4 vanhentaa getDirectoryPathin (pickDirectory palauttaa content://-osoitteen). Treenikansio
    // luetaan tiedostopolkuna Kaikkien tiedostojen käyttö -luvalla, joten polku on tässä oikea; vaihto vaatisi
    // tiedostokerroksen uusimisen SAF:lle.
    // ignore: deprecated_member_use
    final dir = await pickOnce(() => FilePicker.getDirectoryPath(dialogTitle: t('Valitse treenikansio')));
    if (dir == null) return;
    // Androidilla toisen sovelluksen (Nextcloud, Seafile, Syncthing…) synkkaamaa kansiota
    // voi lukea vain "Kaikkien tiedostojen käyttö" -luvalla.
    if (Platform.isAndroid && !await Permission.manageExternalStorage.isGranted) {
      final st = await Permission.manageExternalStorage.request();
      if (!st.isGranted) {
        messenger.showSnackBar(
          SnackBar(content: Text(t('Kansion käyttö vaatii luvan "Kaikkien tiedostojen käyttö".'))),
        );
        return;
      }
    }
    if (!context.mounted) return;
    await changeFolder(context, dir);
  }

  // Osio on const-lapsi, joten valikon ListenableBuilder ei rakenna sitä uudelleen: kuunnellaan itse,
  // muuten valinnat (teema, painon lisäys …) tallentuvat, mutta valikko näyttää vanhan valinnan.
  /// Pelkästä kestävyydestä saliin tai molempiin: tarjotaan treeniohjelmaa (kysymykset), jos sitä ei vielä ole.
  Future<void> _changeMode(BuildContext context, String v) async {
    final fromCardio = settings.trainMode == 'cardio';
    settings.setTrainMode(v);
    if (!fromCardio || v == 'cardio' || settings.program != null || !context.mounted) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Tehdäänkö treeniohjelma?')),
        content: Text(
          t(
            'Vastaa muutamaan kysymykseen (tavoite, kokemus, päivät, kesto), niin saat salille valmiin ohjelman. '
            'Voit myös treenata vapaasti ja tehdä ohjelman myöhemmin.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Myöhemmin'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('Tee ohjelma'))),
        ],
      ),
    );
    if (yes == true && context.mounted) {
      final nav = Navigator.of(context);
      nav.push(MaterialPageRoute(builder: (_) => const ProgramScreen()));
      nav.push(MaterialPageRoute(builder: (_) => const IntroScreen()));
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: Listenable.merge([settings, store]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sub = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
    return Card(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (group == SettingsGroup.general) ...[
              SettingHead(Icons.language, redText(context), 'Kieli · Giella'),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: LanguagePicker()),
              SettingHead(Icons.palette_outlined, blueText(context), t('Teema')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ChoiceCards<ThemeMode>(
                  value: settings.themeMode,
                  onChanged: settings.setTheme,
                  artHeight: 62,
                  choices: [
                    Choice(ThemeMode.system, t('Auto'), const ThemeArt(ThemeMode.system)),
                    Choice(ThemeMode.light, t('Vaalea'), const ThemeArt(ThemeMode.light)),
                    Choice(ThemeMode.dark, t('Tumma'), const ThemeArt(ThemeMode.dark)),
                  ],
                ),
              ),
              SettingHead(Icons.format_size, greenText(context), t('Tekstin koko')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextSizePicker(value: settings.textSize, onChanged: settings.setTextSize),
              ),
              // Saamenkielisessä käyttöliittymässä vammatilan ohjeet ja liikevinkit saameksi, suomeksi tai englanniksi.
              if (isSami) ...[
                SettingHead(Icons.healing_outlined, redText(context), t('Vammatilan ohjeet ja liikevinkit')),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ChoiceCards<String>(
                    value: settings.healthLang,
                    onChanged: settings.setHealthLang,
                    artHeight: 28,
                    choices: [
                      const Choice('se', 'Sámegiella', FlagArt(['se'])),
                      Choice('fi', t('Suomi'), const FlagArt(['fi'])),
                      const Choice('en', 'English', FlagArt(['en'])),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(
                    t(
                      'Saamenkieliset ohjeet ja vinkit on tarkistettu vain kielityökaluilla, ei natiivipuhujalla. Voit pitää ne myös suomeksi tai englanniksi.',
                    ),
                    style: sub,
                  ),
                ),
              ],
              // Englanninkielisessä käyttöliittymässä nimet ovat aina englanniksi: valintaa ei tarvita.
              if (!isEnglish) ...[
                SettingHead(Icons.translate, yellowText(context), t('Liikkeiden nimet')),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ChoiceCards<String>(
                    key: const ValueKey('moveNames'),
                    value: settings.moveNames,
                    onChanged: settings.setMoveNames,
                    choices: [
                      Choice('fi', isSami ? 'Sámegiella' : t('Suomi'), FlagArt([isSami ? 'se' : 'fi'])),
                      const Choice('en', 'English', FlagArt(['en'])),
                      Choice('both', t('Molemmat'), FlagArt([isSami ? 'se' : 'fi', 'en'])),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(
                    t(
                      'Liikkeiden ja lajien nimet. Haku löytää ne aina molemmilla kielillä, ja tiedostoihin nimet tallentuvat suomeksi.',
                    ),
                    style: sub,
                  ),
                ),
              ],
              // Akunsäästö: saako Gievra toimia taustalla (treeni ei pysähdy näytön sammuessa).
              if (BatteryHelp.supported) const BatterySettingsTile(),
            ],
            if (group == SettingsGroup.home) HomeLayoutSettings(), // ei const: asetukset muuttuvat
            if (group == SettingsGroup.training) ...[
              SettingHead(Icons.flag_outlined, redText(context), t('Mitä treenaat?')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TrainModePicker(value: settings.trainMode, onChanged: (v) => _changeMode(context, v)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                child: Text(
                  t(
                    'Sali: salitreenit ja ohjelma. Liikunta: juoksu, pyöräily, hiihto ja muut lajit. Molemmat: '
                    'etusivulla valinta Sali / Liikunta.',
                  ),
                  style: sub,
                ),
              ),
              if (settings.trainMode != 'gym') ...[
                SettingHead(Icons.pool, blueText(context), t('Uinnin vauhti')),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ChoiceCards<bool>(
                    key: const ValueKey('swimPace'),
                    value: settings.swimPer100m,
                    onChanged: settings.setSwimPer100,
                    choices: [
                      Choice(false, 'min/km', IconArt([(Icons.straighten, blueText(context))])),
                      Choice(true, 'min/100 m', IconArt([(Icons.pool, blueText(context))])),
                    ],
                  ),
                ),
              ],
              SettingHead(Icons.add_circle_outline, greenText(context), t('Painon lisäys (kg)')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ChoiceCards<double>(
                  value: settings.weightStep,
                  onChanged: settings.setWeightStep,
                  choices: [
                    const Choice(1, '1', PlateArt(22, Color(0xFF00843D))),
                    Choice(1.25, fmtNum(1.25), const PlateArt(26, Color(0xFFE0A800))),
                    Choice(2.5, fmtNum(2.5), const PlateArt(32, Sami.blue)),
                    const Choice(5, '5', PlateArt(40, Sami.red)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: IconTile(Icons.fitness_center, redText(context), size: 38),
                title: RowTitle(t('Levyt ja tanko')),
                subtitle: WordFit(
                  [
                    t('Levylaskuri: {0} · tanko {1} kg', [
                      settings.plates.map(fmtNum).join(', '),
                      fmtNum(settings.barKg),
                    ]),
                    settings.hexBarKg == null
                        ? t('hex bar: ei asetettu')
                        : t('hex bar {0} kg', [fmtNum(settings.hexBarKg!)]),
                  ].join(' · '),
                  style: sub,
                ),
                onTap: () => showPlateSheet(context),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: IconTile(Icons.directions_bike, greenText(context), size: 38),
                title: RowTitle(t('Lämmittelylaitteet')),
                subtitle: WordFit(settings.equipment.map((e) => t(e.name)).join(', '), style: sub),
                trailing: TextButton(
                  onPressed: () => settings.setEquipment([...Settings.defaultEquipment]),
                  child: Text(t('Palauta')),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                child: Text(t('Laitteita voi lisätä ja poistaa uuden treenin Muokkaa-napista.'), style: sub),
              ),
              // Painoehdotus salitreenissä (käyttäjä 25.11.): koko ehdotus, vain edellisen kerran paras sarja tai pois.
              SettingHead(Icons.auto_awesome, yellowText(context), t('Painoehdotus')),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Text(switch (settings.suggestMode) {
                  'best' => t('Sarjan kirjauksessa näkyy paras sarja 6 viikon ajalta ja ohjelman tavoite.'),
                  'off' => t(
                    'Sarjan kirjauksessa ei näy tietokorttia; paino alkaa edellisen kerran parhaasta sarjasta.',
                  ),
                  _ => t('Tavoite, ehdotettu työsarja ja edellisen kerran paras sarja.'),
                }, style: sub),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ChoiceCards<String>(
                  key: const ValueKey('suggestMode'),
                  value: settings.suggestMode,
                  onChanged: settings.setSuggestMode,
                  choices: [
                    for (final (v, l, icon) in [
                      ('suggest', t('Ehdotus'), (Icons.auto_awesome, yellowText(context))),
                      ('best', t('Paras 6 vk'), (Icons.emoji_events_outlined, redText(context))),
                      ('off', t('Pois'), (Icons.visibility_off_outlined, cs.onSurfaceVariant)),
                    ])
                      Choice(v, l, IconArt([icon])),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                secondary: bigText(context) ? null : IconTile(Icons.lightbulb_outline, yellowText(context), size: 38),
                title: RowTitle(t('Vinkit ja edistyminen')),
                subtitle: WordFit(t('Edistyminen etusivulla ja kevennysviikon ehdotukset.'), style: sub),
                value: settings.tips,
                onChanged: settings.setTips,
              ),
              if (settings.tips) ...[
                SettingHead(Icons.trending_down, greenText(context), t('Ehdota kevennystä (viikon välein)')),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ChoiceCards<int>(
                    value: settings.deloadEvery,
                    onChanged: settings.setDeloadEvery,
                    choices: [
                      for (final n in const [4, 5, 6, 8]) Choice(n, '$n', WeeksArt(n)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
            if (group == SettingsGroup.rest) ...[
              SwitchListTile(
                secondary: bigText(context) ? null : IconTile(Icons.timer_outlined, blueText(context), size: 38),
                title: RowTitle(t('Palautusajastin')),
                subtitle: WordFit(
                  t(
                    'Sarjan tallennus käynnistää palautuksen: raskaissa ja lähellä maksimia pidempi, kevennysviikolla lyhyempi. Ohjelman liikkeillä ohjelman tauko.',
                  ),
                  style: sub,
                ),
                value: settings.restTimer,
                onChanged: (v) async {
                  settings.setRestTimer(v);
                  // Ilmoitus näkyy ja soi myös näytön ollessa pois päältä tai toisessa sovelluksessa.
                  if (v && RestTimer.native) {
                    RestTimer.notificationsOk = (await Permission.notification.request()).isGranted;
                  }
                },
              ),
              // Kahden kiellon jälkeen Android ei enää kysy ilmoituslupaa: kerrotaan se tässä (yötesti 20.11., käyttäjä).
              if (RestTimer.native && !isDemo && (settings.restTimer || settings.ongoingNote))
                const NotificationsBlockedTile(),
              if (settings.restTimer && !isDemo) ...[
                // Kuuntele-painike otsikkoriville: neljä ääntä saa koko leveyden (saameksi "Doarggistus"
                // kutistui kapealla puhelimella lukukelvottomaksi).
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
                  child: Row(
                    children: [
                      Expanded(child: Text(t('Ilmoitusääni'), style: sub)),
                      IconButton(
                        tooltip: t('Kuuntele'),
                        visualDensity: VisualDensity.compact,
                        onPressed: RestTimer.preview,
                        icon: const Icon(Icons.volume_up_outlined),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ChoiceCards<String>(
                    value: settings.restSound,
                    onChanged: (v) {
                      settings.setRestSound(v);
                      RestTimer.preview();
                    },
                    choices: [
                      for (final (v, l, icon) in [
                        ('pling', 'Pling', (Icons.music_note, blueText(context))),
                        ('boop', 'Boop', (Icons.graphic_eq, greenText(context))),
                        ('chime', t('Kello'), (Icons.notifications_active_outlined, yellowText(context))),
                        ('none', t('Värinä'), (Icons.vibration, cs.onSurfaceVariant)),
                      ])
                        Choice(v, l, IconArt([icon])),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const _RestTimes(),
              ],
              if (!isDemo && Platform.isAndroid)
                SwitchListTile(
                  secondary: bigText(context)
                      ? null
                      : IconTile(Icons.notifications_outlined, redText(context), size: 38),
                  title: RowTitle(t('Ilmoitus käynnissä olevasta treenistä')),
                  subtitle: WordFit(
                    t('Pudotusvalikossa näkyy esim. "Salitreeni käynnissä" ja kulunut aika, kunnes treeni on valmis.'),
                    style: sub,
                  ),
                  value: settings.ongoingNote,
                  onChanged: settings.setOngoingNote,
                ),
            ],
            if (group == SettingsGroup.body) ...[
              _cap(context, t('Keho')),
              // Syntymävuosi ja sukupuoli ensimmäisenä (käyttäjä 16.11.): tarkempi maksimisyke ja kalorit.
              MergeSemantics(
                child: ListTile(
                  key: const ValueKey('birthSexSettings'),
                  leading: IconTile(Icons.cake_outlined, yellowText(context), size: 38),
                  title: RowTitle(t('Syntymävuosi ja sukupuoli')),
                  subtitle: WordFit(
                    settings.birthYear == null
                        ? t('Valinnainen: tarkempi maksimisyke ja kalorit')
                        : [
                            '${settings.birthYear}',
                            if (settings.sex != null) settings.sex == 'mies' ? t('mies') : t('nainen'),
                          ].join(' · '),
                    style: sub,
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => askHrProfile(context),
                ),
              ),
              SwitchListTile(
                secondary: bigText(context)
                    ? null
                    : IconTile(Icons.monitor_weight_outlined, blueText(context), size: 38),
                title: RowTitle(t('Kehonpainon seuranta')),
                subtitle: WordFit(
                  t('Aamupaino kysytään etusivulla kerran päivässä. Painon kehitys ja painoindeksi tilastoissa.'),
                  style: sub,
                ),
                value: settings.bodyTracker,
                onChanged: settings.setBodyTracker,
              ),
              // Etusivun painokortti vain Asetukset → Etusivu -sivulla muiden korttien kanssa (käyttäjä 18.11.).
              if (settings.bodyTracker)
                ListTile(
                  leading: IconTile(Icons.monitor_weight_outlined, blueText(context), size: 38),
                  title: RowTitle(t('Paino ja pituus')),
                  subtitle: WordFit(
                    settings.body.isEmpty
                        ? t('Lisää punnitus ja pituus')
                        : [
                            if (settings.body.sorted.lastOrNull case final last?) '${fmtNum(last.$2)} kg',
                            if (settings.body.heightCm != null) '${settings.body.heightCm} cm',
                          ].join(' · '),
                    style: sub,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BodyScreen())),
                ),
              _cap(context, t('Syke')),
              SwitchListTile(
                secondary: bigText(context) ? null : IconTile(Icons.watch_outlined, greenText(context), size: 38),
                title: RowTitle(t('Sykemittari ja älykello')),
                subtitle: WordFit(
                  t('Kirjaa kellosta kesto, kalorit sekä keski- ja maksimisyke treeneihin ja liikuntaan.'),
                  style: sub,
                ),
                value: settings.watch,
                onChanged: settings.setWatch,
              ),
              // Omat tiedot sykkeeseen: myös ilman sykevyötä (kellon syke Health Connectista, käyttäjä 15.11.).
              // Oma semanttinen solmu kuten sykevyörivillä: muuten ruudunlukija luki rivin koko sivun alueena
              // (testikierros 15.11.: rivin alue [0,286][1080,2595]).
              MergeSemantics(
                child: ListTile(
                  key: const ValueKey('hrProfileSettings'),
                  leading: IconTile(Icons.favorite_border, redText(context), size: 38),
                  title: RowTitle(t('Sykealueet ja kalorit')),
                  subtitle: WordFit(hrProfileSummary(), style: sub),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => askHrProfile(context), // osio kuuntelee asetuksia: rivi päivittyy tallennuksesta
                ),
              ),
              // Sykevyö Bluetoothilla (Android): syke treenin aikana, keskisyke ja maksimi treeniin.
              if (hr.available)
                ListenableBuilder(
                  listenable: hr,
                  // Oma semanttinen solmu: muuten TalkBack luki rivin koko listan alueena (viereiset kytkimet sen sisällä).
                  builder: (context, _) => MergeSemantics(
                    key: const ValueKey('hrTile'),
                    child: ListTile(
                      leading: IconTile(Icons.monitor_heart_outlined, redText(context), size: 38),
                      title: RowTitle(t('Sykevyö')),
                      subtitle: WordFit(
                        hr.name ?? t('Polar H10, Verity Sense, Garmin HRM ym. Bluetoothilla: syke treenin aikana.'),
                        style: sub,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HrScreen())),
                    ),
                  ),
                ),
              // Päivän askeleet Health Connectista (Android; oletus pois): etusivun kortti ja tilastojen välilehti.
              if (stepsSupported)
                SwitchListTile(
                  secondary: bigText(context) ? null : IconTile(Icons.directions_walk, blueText(context), size: 38),
                  title: RowTitle(t('Päivän askeleet')),
                  subtitle: WordFit(
                    t(
                      'Askeleet päivittäin Health Connectista (esim. puhelin ja Oura) ilman päällekkäisyyksiä: etusivulla '
                      'ja tilastoissa. Vain luku; treeneihin ei kosketa.',
                    ),
                    style: sub,
                  ),
                  value: settings.dailySteps,
                  onChanged: (v) async {
                    settings.setDailySteps(v);
                    if (!v) return;
                    // Vain askelten lukulupa (ei harjoituksia, sykettä eikä kaloreita).
                    await dailySteps.requestPermission();
                  },
                ),
              // Vanhemmat askeleet historialuvalla (kun Health Connect tukee sitä).
              if (stepsSupported && settings.dailySteps) StepsHistoryTile(),
              // Tehdyn liikunnan lisäys Health Connectista etusivun painikkeesta (Android, kestävyyslajit; oletus pois).
              if (!isDemo && Platform.isAndroid && settings.sports)
                SwitchListTile(
                  secondary: bigText(context) ? null : IconTile(Icons.sync, greenText(context), size: 38),
                  title: RowTitle(t('Lisää tehty liikunta Health Connectista')),
                  subtitle: WordFit(
                    t(
                      'Etusivulle painike, josta kellon tai muun sovelluksen Health Connectiin tallentama liikunta '
                      'lisätään Gievraan: laji, aika, matka, syke, kalorit ja askeleet.',
                    ),
                    style: sub,
                  ),
                  value: settings.hcImport,
                  // Lupa heti päälle kytkettäessä kuten askeleissa ja unessa (testi 18.11.: uusi käyttäjä ei saanut
                  // lupakyselyä lainkaan, koska tarkistus ilman lupaa palauttaa tyhjän eikä painiketta näytetty).
                  onChanged: (v) async {
                    settings.setHcImport(v);
                    if (!v) return;
                    final ok =
                        await HealthConnect.status() == 'available' &&
                        await HealthConnect.request(import: true).catchError((_) => false);
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            t(
                              'Liikunnan lisäys tarvitsee luvan lukea harjoitukset Health Connectista. Voit antaa sen myöhemmin.',
                            ),
                          ),
                        ),
                      );
                    }
                    HealthImportButton.refresh();
                  },
                ),
            ],
            if (group == SettingsGroup.storage) ...[
              if (!isDemo)
                FutureBuilder(
                  future: _rootDir(),
                  builder: (context, snap) => ListTile(
                    title: RowTitle(t('Treenikansio (.md)')),
                    subtitle: Text(
                      '${snap.data?.path ?? ''}\n${t('Valitse esim. Nextcloud-, Seafile-, ownCloud- tai Drive-synkattu kansio.')}',
                      style: sub,
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.folder_open),
                    onTap: () => _pickFolder(context),
                  ),
                ),
              if (settings.folder != null && !isDemo)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: TextButton(
                    onPressed: () => changeFolder(context, null),
                    child: Text(t('Palauta oletuskansio')),
                  ),
                ),
              // Sovelluksen omat kopiot: oletuskansio (Android/data) ei näy puhelimen tiedostonhallinnassa, joten
              // tallennus ja jakaminen tästä.
              if (!isDemo) _AutoBackups(),
            ],
          ],
        ),
      ),
    );
  }
}

// --- Dialogit -------------------------------------------------------------

Widget _h(String t) => Semantics(
  header: true,
  container: true,
  child: Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 6),
    child: WordFit(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
  ),
);

Widget _bullets(BuildContext context, List<(String, String)> items) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    for (final (b, tx) in items)
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: '•  '),
              if (b.isNotEmpty)
                TextSpan(
                  text: '$b ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              TextSpan(text: tx),
            ],
          ),
        ),
      ),
  ],
);

Future<void> showAbout(BuildContext context) async {
  final info = await PackageInfo.fromPlatform();
  if (!context.mounted) return;
  final cs = Theme.of(context).colorScheme;
  final platform = isDemo ? t('verkkodemo') : (Platform.isAndroid ? 'Android' : t('työpöytä'));
  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      icon: const AppLogo(size: 56),
      title: Column(
        children: [
          const WordFit(AppInfo.fullName, textAlign: TextAlign.center),
          // Iskulause käännettynä (tarkistus 17.11.: oli suomeksi kaikilla kielillä).
          Text(
            t('Sinun treenisi, sinun tiedostosi.'),
            style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic),
          ),
          Text(
            t('Versio {0} ({1})', [info.version, platform]),
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
        ],
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WordFit(
            t('Maksuton ja avoin treenipäiväkirja salille ja kuntoiluun.'),
            style: TextStyle(fontStyle: FontStyle.italic),
          ),
          _h(t('Tekijä')),
          const Text(AppInfo.author, style: TextStyle(fontWeight: FontWeight.w700)),
          Wrap(
            spacing: 4,
            children: [
              TextButton(
                onPressed: () => _open('mailto:${AppInfo.feedbackEmail}'),
                child: const Text(AppInfo.feedbackEmail),
              ),
              if (AppInfo.github != null) TextButton(onPressed: () => _open(AppInfo.github!), child: Text(t('GitHub'))),
            ],
          ),
          _h(t('Treenit ovat sinun')),
          WordFit(
            t(
              'Jokainen treeni tallentuu tavallisena Markdown-tiedostona (.md) valitsemaasi kansioon, '
              'yksi tiedosto treeniä kohden. Tiedostot aukeavat millä tahansa tekstieditorilla tai '
              'esimerkiksi Obsidianilla, ja ne kulkevat laitteelta toiselle Nextcloudin, Seafilen, '
              'ownCloudin tai Driven kautta.',
            ),
          ),
          _h(t('Tietosuoja')),
          Text(
            t(
              'Sovelluksessa ei ole tiliä, mainoksia eikä analytiikkaa, eikä se lähetä tietoja '
              'minnekään. Treenit pysyvät omassa kansiossasi.',
            ),
          ),
          const SizedBox(height: 6),
          // Sama sisältö kuin Health Connectin tietosuojalinkin natiivinäkymässä (PrivacyActivity.kt).
          Text(
            t(
              'Health Connectista Gievra lukee vain ne tiedot, joihin annat luvan, ja vain itse käyttöön ottamiisi '
              'toimintoihin: treenien tuonti ja syke, askeleet sekä valinnaiset Uni- ja Palautuminen-kortit yöarvoineen '
              '(oletuksena pois). Tiedot tallentuvat vain kansioosi (askeleet.md, uni.md), eikä Gievra kirjoita '
              'Health Connectiin. Luvat voi perua Health Connectin asetuksista.',
            ),
          ),
          _h(t('Saamelainen teema')),
          Text(
            t(
              'Värit ja aurinko/kuu-ympyrä tulevat saamen lipusta, ja koristenauha on lainattu gáktin '
              'reunuksista. Kalenterissa kuukaudet näkyvät myös pohjoissaameksi.',
            ),
          ),
          _h(t('Kartat')),
          Text(
            t(
              'Karttatiedot {0}, lisenssi ODbL 1.0. Rannikot ja rajat pienillä mittakaavoilla: Natural Earth '
              '(public domain). Kunta- ja maakuntarajat: Tilastokeskus, CC BY 4.0.',
              [MapCredits.osm],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            t(
              'Muiden maiden aluerajat: Ruotsi, Norja, Tanska, Islanti, Espanja ja Irlanti {0} (ODbL). Iso-Britannia: '
              'Office for National Statistics, Open Government Licence v3.0; sisältää OS:n aineistoa '
              '© Crown copyright and database right 2024.',
              [MapCredits.osm],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            t(
              'Korkeustiedot (Suomi): Maanmittauslaitos, Korkeusmalli 10 m (2019), CC BY 4.0; muunnettu Gievraa varten '
              '25 metrin ruudukoksi.',
            ),
          ),
          const SizedBox(height: 6),
          Text(
            t(
              'Korkeustiedot (Ruotsi, Norja, Tanska, Islanti, Iso-Britannia, Espanja ja Irlanti): Copernicus DEM GLO-30, '
              'muunnettu Gievraa varten noin 30 metrin ruudukoksi.',
            ),
          ),
          // Copernicus DEM -lisenssin vaatimat ilmoitus ja vastuuvapauslauseke sellaisenaan (ei käännetä).
          const Text('$copernicusAttribution.', style: TextStyle(fontSize: 12)),
          const Text(
            'The organisations in charge of the Copernicus programme by law or by delegation do not incur any '
            'liability for any use of the Copernicus WorldDEM-30.',
            style: TextStyle(fontSize: 12),
          ),
          TextButton(onPressed: () => _open(MapCredits.osmUrl), child: const Text(MapCredits.osm)),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => LicensesScreen(version: info.version))),
            icon: const Icon(Icons.code, size: 18),
            label: Text(t('Avoin lähdekoodi ja lisenssit')),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => LicensesScreen(version: info.version))),
          child: Text(t('Lisenssit')),
        ),
        FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Sulje'))),
      ],
    ),
  );
}

Future<void> showFeedback(BuildContext context) => showDialog(
  context: context,
  builder: (ctx) => AlertDialog(
    title: Text(t('Lähetä palautetta')),
    // Vieritettävä: suurella tekstillä (Asetukset → Tekstin koko) sisältö ei mahdu korkeuteen.
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('Virheet, puuttuvat liikkeet, toiveet ja ideat ovat tervetulleita.')),
          const SizedBox(height: 8),
          Text(t('Voit kirjoittaa suomeksi, saameksi tai englanniksi.')),
          const SizedBox(height: 8),
          Text(
            t('Jos jokin ei toimi, käytä mieluummin Ilmoita ongelmasta: se liittää mukaan tarvittavat tiedot.'),
            style: Theme.of(ctx).textTheme.bodySmall,
          ),
          TextButton.icon(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BugReportScreen()));
            },
            icon: const Icon(Icons.bug_report_outlined, size: 18),
            label: Text(t('Ilmoita ongelmasta')),
          ),
          const SizedBox(height: 6),
          // Osoite näkyy ja kopioituu, koska sähköpostilinkki ei toimi ilman sähköpostiohjelmaa.
          Row(
            children: [
              const Expanded(
                child: SelectableText(AppInfo.feedbackEmail, style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              TextButton(
                onPressed: () {
                  Clipboard.setData(const ClipboardData(text: AppInfo.feedbackEmail));
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(t('Osoite kopioitu'))));
                },
                child: Text(t('Kopioi')),
              ),
            ],
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => _open('mailto:${AppInfo.feedbackEmail}?subject=${Uri.encodeComponent(t('Gievra-palaute'))}'),
        child: Text(t('Avaa sähköposti')),
      ),
      if (AppInfo.github != null)
        TextButton(onPressed: () => _open(AppInfo.issues!), child: Text(t('Tee ilmoitus GitHubissa'))),
      FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Sulje'))),
    ],
  ),
);

Future<void> showSupport(BuildContext context) => showDialog(
  context: context,
  builder: (ctx) => AlertDialog(
    scrollable: true,
    title: Text(t('Osallistu ja tue')),
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t(
            '{0} on maksuton ja avoin sovellus kaikille salista ja kuntoilusta kiinnostuneille. Siinä '
            'ei ole mainoksia, tilauksia eikä maksullisia lisäosia, eikä tule olemaan.',
            [AppInfo.fullName],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          t(
            'Gievra on vapaa ohjelma GNU GPL v3.0 -lisenssillä: sen lähdekoodia saa käyttää, tutkia, '
            'muokata ja jakaa, kunhan muokatut versiot jaetaan samalla lisenssillä. Sovellus käyttää '
            'avoimen lähdekoodin kirjastoja, jotka on lueteltu kohdassa Tietoa → Avoin lähdekoodi ja '
            'lisenssit.',
          ),
          style: TextStyle(fontSize: 13, color: Theme.of(ctx).colorScheme.onSurfaceVariant),
        ),
        _h(t('Näin voit auttaa')),
        _bullets(ctx, [
          (t('Ehdota liikkeitä:'), t('kerro, jos luettelosta puuttuu salilla yleinen liike.')),
          (t('Ilmoita virheistä:'), t('kerro, jos jokin ei toimi tai treeni ei tallennu oikein.')),
          (t('Ehdota ideoita:'), t('uusia ominaisuuksia, tilastoja tai käyttöliittymän muutoksia.')),
          (t('Saavutettavuus:'), t('kerro, mikä helpottaisi käyttöä esimerkiksi näkö- tai liikuntavamman kanssa.')),
          (t('Käännökset:'), t('auta tuomaan sovellus saameksi.')),
          (t('Osallistu kehitykseen:'), t('lähdekoodi on avointa, ja korjaukset ovat tervetulleita.')),
        ]),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              onPressed: () {
                Navigator.pop(ctx);
                showFeedback(context);
              },
              child: Text(t('Lähetä palautetta')),
            ),
            if (AppInfo.github != null)
              OutlinedButton(onPressed: () => _open(AppInfo.github!), child: Text(t('GitHub'))),
          ],
        ),
        _h(t('Miksi tukea?')),
        Text(
          t(
            'Sovelluksen kehittäminen ja ylläpito tehdään vapaa-ajalla. Tarjoamalla kahvit tuet '
            'suoraan tätä työtä:',
          ),
        ),
        const SizedBox(height: 6),
        _bullets(ctx, [
          ('', t('sovellus pysyy maksuttomana ja mainoksettomana kaikille')),
          (
            '',
            t(
              'sovellus pysyy ajan tasalla, ja Windows- ja Linux-versiot valmistuvat, kun sovellus on '
              'hiottu valmiiksi',
            ),
          ),
          ('', t('saamenkielinen versio ja uudet ominaisuudet etenevät nopeammin')),
        ]),
        const SizedBox(height: 10),
        Center(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Sami.yellow, foregroundColor: Colors.black),
            onPressed: () => _open(AppInfo.coffee),
            icon: const Text('☕', style: TextStyle(fontSize: 18)),
            label: Text(t('Buy me a coffee'), style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          t('Tuki on vapaaehtoista eikä avaa mitään lisäominaisuuksia: sovellus pysyy kaikille maksuttomana.'),
          style: TextStyle(fontSize: 12, color: Theme.of(ctx).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        Text(t('Giitu! Kiitos, että tuet sovellusta!'), style: TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
    actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Sulje')))],
  ),
);

/// Tauon lopetus käsin. Tänään alkanut tauko kestäisi koko päivän (myös tämän päivän treenit näkyisivät tauon
/// aikana tehtyinä), joten kysytään, jätetäänkö se vai poistetaanko.
Future<void> stopPause(BuildContext context) async {
  final pause = settings.activePause;
  if (pause == null) return;
  final today = dateOnly(DateTime.now());
  if (pause.start.isBefore(today)) {
    settings.endPause();
    return;
  }
  final choice = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(t('Tauko kesti vain päivän')),
      content: Text(
        t(
          'Tauko alkoi tänään. Jos jätät sen, koko päivä merkitään tauoksi, myös tämän päivän treenit. '
          'Poista tauko, jos lisäsit sen vahingossa.',
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Peruuta'))),
        TextButton(onPressed: () => Navigator.pop(ctx, 'remove'), child: Text(t('Poista tauko'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, 'keep'), child: Text(t('Jätä tauko'))),
      ],
    ),
  );
  if (settings.activePause != pause) return;
  if (choice == 'keep') settings.endPause(today);
  if (choice == 'remove' && context.mounted) removePauseUndo(context, pause);
}

/// Poistaa tauon ja näyttää kumoamismahdollisuuden.
void removePauseUndo(BuildContext context, Pause pause) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  settings.removePause(pause);
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(t('Tauko poistettu')),
        // Toiminnollinen ilmoitus ei katoa itsestään (persist oletuksena true): ilman tätä "Kumoa" jäi ruudulle
        // kaikille sivuille ja peitti alareunan painikkeet (Samsung 15.11.).
        persist: false,
        duration: const Duration(seconds: 6),
        action: SnackBarAction(label: t('Kumoa'), onPressed: () => settings.restorePause(pause)),
      ),
    );
}

/// Päivät osuvat aiemmalle tauolle: kysytään ennen korvaamista (3.12.). Ohinapautus ei sulje (kaksoisnapautus).
Future<bool> _askReplacePauses(BuildContext context, List<Pause> replaced) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(t('Korvataanko aiempi tauko?')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('Tauko osuu samoille päiville. Nämä tauot poistuvat:')),
              const SizedBox(height: 8),
              for (final p in replaced)
                Text(
                  '${p.injury ? '🩹' : (p.sick ? '🤒' : '🏖')} ${numDate(p.start, year: true)} – '
                  '${p.end == null ? t('lopetan itse') : numDate(p.end!, year: true)}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Peruuta'))),
          FilledButton(
            key: const ValueKey('pauseReplace'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('Korvaa')),
          ),
        ],
      ),
    ) ==
    true;

/// Tauon aloitus tai muokkaus ([edit]). Päättymispäivä on valinnainen: lomalla viimeinen päivä etukäteen, jolloin
/// tauko päättyy itsestään; sairastaessa usein auki ja lopetetaan käsin (käyttäjä 16.11.). Alkupäivä voi olla
/// tulevaisuudessa (loma ensi viikolla).
Future<void> showPauseDialog(BuildContext context, {Pause? edit}) async {
  var reason = edit?.reason ?? 'sairas';
  var start = edit?.start ?? dateOnly(DateTime.now());
  DateTime? end = edit?.end;
  final today = dateOnly(DateTime.now());
  // Päivämäärä kielen muodossa (englanniksi 12/1/2026; ennen aina suomalainen 1.12.2026, yötesti 1.12. Samsung en).
  String d(DateTime x) => numDate(x, year: true);
  // Päivärivi: nimi vasemmalla yhdellä rivillä, arvo oikealla (pienenee tarvittaessa), koko rivi napautettava.
  Widget dateRow(
    Key key,
    IconData icon,
    String label,
    String value,
    VoidCallback onTap, {
    bool muted = false,
    VoidCallback? onClear,
  }) => Builder(
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return InkWell(
        key: key,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 12, onClear == null ? 14 : 4, 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: cs.onSurfaceVariant),
              const SizedBox(width: 10),
              Text(label, maxLines: 1, softWrap: false),
              const SizedBox(width: 10),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: muted ? cs.onSurfaceVariant : cs.onSurface,
                    ),
                  ),
                ),
              ),
              if (onClear != null)
                IconButton(
                  key: const ValueKey('pauseEndClear'),
                  tooltip: t('Ei päättymispäivää'),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: onClear,
                ),
            ],
          ),
        ),
      );
    },
  );

  var asking = false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: WordFit(edit == null ? t('Tauko treenaamisesta') : t('Muokkaa taukoa')),
        // Suurella tekstillä matalalla näytöllä sisältö vierii (ei ylivuotoa alareunassa).
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Syyt kolmena samankokoisena ruutuna rivissä (emoji sanan päällä): sirut rivittyivät epätasaisesti ja
              // päivämääräpainikkeet olivat eri levyisiä (käyttäjä 16.11.: "sekava").
              Row(
                children: [
                  for (final (i, (v, l)) in [
                    ('sairas', t('🤒 Sairas')),
                    ('loma', t('🏖 Loma')),
                    ('vamma', t('🩹 Vamma')),
                  ].indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: Material(
                        key: ValueKey('pause_$v'),
                        color: reason == v
                            ? Sami.yellow.withValues(alpha: .22)
                            : Theme.of(ctx).colorScheme.surfaceContainerHigh,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: reason == v ? yellowText(ctx) : Colors.transparent, width: 1.5),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => set(() => reason = v),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                            child: Column(
                              children: [
                                Text(l.split(' ').first, style: const TextStyle(fontSize: 24)),
                                const SizedBox(height: 2),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    l.split(' ').skip(1).join(' '),
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontWeight: reason == v ? FontWeight.w700 : FontWeight.w500,
                                      color: reason == v ? yellowText(ctx) : Theme.of(ctx).colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              // Päivät kahtena samanlaisena rivinä yhdessä kehyksessä: nimi vasemmalla, päivä oikealla.
              Material(
                color: Theme.of(ctx).colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    dateRow(
                      const ValueKey('pauseStart'),
                      Icons.calendar_today,
                      start.isAfter(today) ? t('Alkaa') : t('Alkoi'),
                      d(start),
                      () async {
                        final x = await pickDate(ctx, initial: start, first: DateTime(2000), last: addDays(today, 365));
                        if (x != null && ctx.mounted) {
                          set(() {
                            start = dateOnly(x);
                            if (end != null && end!.isBefore(start)) end = start;
                          });
                        }
                      },
                    ),
                    Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: Theme.of(ctx).colorScheme.outlineVariant.withValues(alpha: .5),
                    ),
                    // Viimeinen taukopäivä (valinnainen).
                    dateRow(
                      const ValueKey('pauseEnd'),
                      Icons.event_available,
                      t('Päättyy'),
                      end == null ? t('lopetan itse') : d(end!),
                      () async {
                        final x = await pickDate(
                          ctx,
                          initial: end ?? (start.isAfter(today) ? start : today),
                          first: start,
                          last: addDays(start, 730),
                        );
                        if (x != null && ctx.mounted) set(() => end = dateOnly(x));
                      },
                      muted: end == null,
                      onClear: end == null ? null : () => set(() => end = null),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (end != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    t(
                      'Tauko päättyy itsestään {0} jälkeen. Voit muuttaa päiviä myöhemmin etusivulta tai kalenterista.',
                      [d(end!)],
                    ),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              Text(
                // Tauko jatkuu, kunnes käyttäjä lopettaa sen; treeni ja liikunta ovat silti sallittuja (käyttäjä 16.11.).
                reason == 'loma'
                    ? t(
                        'Treenata ja liikkua voi silti; sovellus vain muistuttaa tauosta. Lyhyt loma ei juuri vaikuta '
                        'voimaan; pidemmän jälkeen sovellus ehdottaa aluksi kevyempiä kuormia.',
                      )
                    : t(
                        'Lepää ja parane. Kävely ja treeni ovat silti sallittuja; sovellus vain muistuttaa tauosta. '
                        'Tauon jälkeen noin kaksi viikkoa kevyempiä kuormia ja vähemmän sarjoja tauon pituuden mukaan.',
                      ),
                style: TextStyle(fontSize: 13, color: Theme.of(ctx).colorScheme.onSurfaceVariant),
              ),
              if (end == null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    t('Tauko jatkuu, kunnes lopetat sen.'),
                    style: TextStyle(fontSize: 13, color: Theme.of(ctx).colorScheme.onSurfaceVariant),
                  ),
                ),
              // Aiemmat tauot: vahingossa lisätyn voi poistaa (uusimmat ensin).
              if (edit == null && settings.pauses.any((pause) => pause.end != null && pause.end!.isBefore(today))) ...[
                const SizedBox(height: 12),
                Text(t('Aiemmat tauot'), style: const TextStyle(fontWeight: FontWeight.w600)),
                for (final pause
                    in settings.pauses
                        .where((pause) => pause.end != null && pause.end!.isBefore(today))
                        .toList()
                        .reversed
                        .take(3))
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${pause.injury ? '🩹' : (pause.sick ? '🤒' : '🏖')} ${shortDate(pause.start)}–${shortDate(pause.end!)}',
                        ),
                      ),
                      IconButton(
                        tooltip: t('Poista tauko'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () {
                          removePauseUndo(context, pause);
                          set(() {});
                        },
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Peruuta'))),
          FilledButton(
            key: const ValueKey('pauseSave'),
            onPressed: () async {
              if (asking) return;
              final replaced = settings.replacedPauses(edit, start, end);
              if (replaced.isNotEmpty) {
                asking = true;
                final yes = await _askReplacePauses(ctx, replaced);
                asking = false;
                // Peruuta: takaisin taukoikkunaan, valinnat tallella.
                if (!yes || !ctx.mounted) return;
              }
              Navigator.pop(ctx, true);
            },
            child: Text(edit == null ? t('Aloita tauko') : t('Tallenna')),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return;
  if (edit == null) {
    settings.startPause(reason, start, end);
  } else {
    settings.updatePause(edit, reason, start, end);
  }
}

/// Treenikansion vaihto: jos nykyisessä kansiossa on tiedostoja, kysytään kopioidaanko ne uuteen.
/// Kopiointi ei ylikirjoita uuden kansion tiedostoja, ja alkuperäiset jäävät vanhaan kansioon.
Future<void> changeFolder(BuildContext context, String? newDir) async {
  final messenger = ScaffoldMessenger.of(context);
  final old = await store.rootDir();
  final target = newDir == null ? await store.defaultDir() : Directory(newDir);
  if (p.equals(old.path, target.path)) return;
  final oldFiles = await Settings.mdFiles(old);
  final newFiles = await Settings.mdFiles(target);
  var copy = false;
  if (oldFiles.isNotEmpty && context.mounted) {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Kopioidaanko treenit?')),
        content: Text(
          '${t('Nykyisessä kansiossa on {0} tiedostoa (treenit, asetukset ja ohjelma).', [oldFiles.length])} '
          '${newFiles.isEmpty ? t('Uusi kansio on tyhjä.') : t('Uudessa kansiossa on jo {0} .md-tiedostoa.', [newFiles.length])}\n\n'
          '${t('Kopioidaanko treenit uuteen kansioon? Uuden kansion tiedostoja ei ylikirjoiteta, ja alkuperäiset '
          'jäävät myös vanhaan kansioon.')}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Peruuta'))),
          TextButton(onPressed: () => Navigator.pop(ctx, 'no'), child: Text(t('Älä kopioi'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'copy'), child: Text(t('Kopioi'))),
        ],
      ),
    );
    if (choice == null) return;
    copy = choice == 'copy';
  }
  var msg = '';
  if (copy) {
    try {
      final (c, sk) = await Settings.copyMdFiles(old, target);
      msg = sk > 0
          ? t('Kopioitu {0} tiedostoa, {1} oli jo uudessa kansiossa. ', [c, sk])
          : t('Kopioitu {0} tiedostoa. ', [c]);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(t('Kopiointi epäonnistui: {0}', [errorText(e)]))));
      return;
    }
  }
  await settings.setFolder(newDir);
  await store.reload();
  await dailySteps.load(); // uuden kansion askeleet.md
  await sleepData.load(); // ja uni.md
  messenger.showSnackBar(SnackBar(content: Text(t('{0}Löytyi {1} treeniä.', [msg, store.workouts.length]))));
}

String _mmss(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

/// Palautusajat kuormaluokittain: oletus ohjelman (tai tutkimusten) mukaan, oma säätö ±15 s.
class _RestTimes extends StatelessWidget {
  const _RestTimes();

  // const-lapsi: kuunnellaan asetuksia itse, muuten ±15 s ei näkyisi heti.
  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: settings, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sub = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
    final defs = restDefaults(settings.program);
    final labels = [
      t('Kevyt kuorma (yli 12 toistoa)'),
      t('Keskiraskas (6–12 toistoa)'),
      t('Raskas (1–5 toistoa tai lähellä maksimia)'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('Palautusajat'), style: sub),
          for (var c = 0; c < 3; c++)
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(labels[c], style: const TextStyle(fontSize: 13)),
                      Text(
                        settings.restAdjust[c] == 0
                            ? (settings.program != null ? t('ohjelmasi oletus') : t('oletus'))
                            : t('oletus {0}, oma säätö {1}{2} s', [
                                _mmss(defs[c]),
                                settings.restAdjust[c] > 0 ? '+' : '',
                                settings.restAdjust[c],
                              ]),
                        style: sub,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '−15 s',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => settings.adjustRest(c, -15),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                SizedBox(
                  width: 44,
                  child: Text(
                    _mmss((defs[c] + settings.restAdjust[c]).clamp(15, 600)),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: '+15 s',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => settings.adjustRest(c, 15),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
          if (settings.restAdjust.any((x) => x != 0))
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  for (var c = 0; c < 3; c++) {
                    settings.adjustRest(c, null);
                  }
                },
                child: Text(t('Palauta oletukset')),
              ),
            ),
          Text(
            t('Eristävät liikkeet ja lämmittelysarjat lyhyemmin. Ei varaa: +30 s. Kevennysviikolla × 0,75.'),
            style: sub,
          ),
        ],
      ),
    );
  }
}

/// "Ilmoitukset estetty" -rivi Palautusajastin-asetuksissa, kun ilmoituslupa puuttuu. Napautus kysyy luvan;
/// jos Android ei enää näytä kysymystä (kielletty kahdesti), avautuvat sovelluksen asetukset.
/// Tila tarkistetaan uudelleen, kun käyttäjä palaa asetuksista.
class NotificationsBlockedTile extends StatefulWidget {
  const NotificationsBlockedTile({super.key, this.check});

  /// Testeille: korvaa lupatarkistuksen.
  final Future<bool> Function()? check;

  @override
  State<NotificationsBlockedTile> createState() => _NotificationsBlockedTileState();
}

class _NotificationsBlockedTileState extends State<NotificationsBlockedTile> with WidgetsBindingObserver {
  bool? _granted;

  Future<bool> _check() => widget.check?.call() ?? Permission.notification.isGranted;

  Future<void> _refresh() async {
    final g = await _check();
    RestTimer.notificationsOk = g;
    if (mounted && g != _granted) setState(() => _granted = g);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _fix() async {
    final st = await Permission.notification.request();
    if (!st.isGranted) await openAppSettings();
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    if (_granted != false) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      key: const ValueKey('notificationsBlocked'),
      leading: IconTile(Icons.notifications_off_outlined, cs.error, size: 38),
      title: WordFit(t('Ilmoitukset estetty')),
      subtitle: WordFit(
        t(
          'Palautusajastimen ja käynnissä olevan treenin ilmoitukset eivät näy. Salli ilmoitukset sovelluksen asetuksista.',
        ),
      ),
      // Koko rivi on painike; pitkä painiketeksti vei rivin lopussa puolet leveydestä ja teksti rivittyi kapeaksi.
      trailing: const Icon(Icons.chevron_right),
      onTap: _fix,
    );
  }
}
