import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../belt_data.dart';
import '../health_update.dart' show HcSnapshot;
import '../models.dart';
import '../sports.dart';
import '../theme.dart';
import 'landscape.dart';
import 'health_sheet.dart';
import 'hr_ui.dart' show askHrProfile;
import 'widgets.dart';
import '../l10n.dart';

/// Sykemittarin / älykellon tiedot: kesto (valinnainen), kalorit, keski- ja maksimisyke.
/// Näkyy vain, kun ☰ → Asetukset → Sykemittari ja älykello on päällä.
class WatchCard extends StatelessWidget {
  final Workout w;
  final bool withDuration; // salitreenissä kesto kellosta korvaa sovelluksen ajastimen
  final VoidCallback onChanged;
  const WatchCard({super.key, required this.w, required this.onChanged, this.withDuration = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // Yläraja estää kirjoitusvirheet (yötesti 21.11.: keskisyke 999 näytti "558 % maksimisykkeestä"); 0 tyhjentää.
    Future<void> ask(String title, int? current, void Function(int?) set, {int def = 0, required double max}) async {
      final v = await askNumber(context, title, (current ?? def).toDouble(), decimals: false, min: 0, max: max);
      if (v == null) return;
      final hadSteps = w.steps != null;
      set(v <= 0 ? null : v.round());
      // Käsin muutettu: ei enää pelkkiä Health Connectin tietoja. Tuodut askeleet lasketaan silti päivään.
      w.setHealthSource(null, newSteps: !hadSteps);
      onChanged();
    }

    Widget box(String emoji, String label, int? value, String unit, VoidCallback onTap) => Expanded(
      child: Material(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Column(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 18)),
                WordFit(
                  value == null ? '–' : '$value\u00A0$unit',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
                WordFit(
                  label,
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Wrap: kapealla rivillä (tekstikoko 2,0) Health Connect -painike siirtyy otsikon alle, eikä otsikko
        // katkea keskeltä sanaa ("WATC⏎H⏎DATA"; yötesti 30.11., käyttäjä 30.11.).
        // Koko leveys: muuten rivi kutistuu ja painike jää kiinni otsikkoon (käyttäjä 2.12.).
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 8,
            children: [
              SectionLabel(t('Kellon tiedot')),
              // Syke ja kalorit kellosta Health Connectin kautta (Android) tai käsin napauttamalla ruutuja.
              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                Padding(
                  // Alaväli sama kuin otsikolla: salitreenissä painike oli kiinni ruuduissa (yötesti 3.12.).
                  padding: const EdgeInsets.only(top: 10, bottom: 8),
                  child: FilledButton.tonalIcon(
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      if (await showHealthSheet(context, w) != true) return;
                      onChanged();
                      messenger.showSnackBar(SnackBar(content: Text(t('Tiedot haettu Health Connectista'))));
                      // Ensimmäinen sykekäyrä ilman omia tietoja: kysytään kerran syntymävuosi ym. (alueet, kalorit).
                      if (shouldAskHrProfile(w) && context.mounted) {
                        settings.markHrProfileAsked();
                        await askHrProfile(context);
                      }
                    },
                    icon: const Icon(Icons.favorite_outline, size: 18),
                    label: Text(t('Health Connect')),
                  ),
                ),
            ],
          ),
        ),
        // Samankorkuiset ruudut myös, kun pitkä sana pienenee yhdessä ("maksimisyke" isolla tekstillä; yötesti 3.12.).
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (withDuration) ...[
                // Treenin kesto (ajastimesta, kellosta tai käsin): sama arvo kuin muualla. Muutos kiinnittää sen.
                box('⌚', t('kesto'), w.minutes, 'min', () async {
                  await ask(
                    t('Kesto kellosta (min)'),
                    w.minutes,
                    (v) {
                      w.watchTime = v != null;
                      w.manualTime = false;
                      w.minutes = v;
                      w.seconds = null; // käsin kirjattu kesto korvaa ajanoton tarkan ajan
                    },
                    def: 60,
                    max: 1440,
                  );
                }),
                const SizedBox(width: 6),
              ],
              box(
                '🔥',
                t('kalorit'),
                w.kcal,
                'kcal',
                () => ask(
                  t('Kalorit (kcal)'),
                  w.kcal,
                  (v) {
                    keepBelt(w);
                    w.kcal = v;
                    w.kcalSource = v == null ? null : 'käsin';
                  },
                  def: 400,
                  max: 10000,
                ),
              ),
              const SizedBox(width: 6),
              box(
                '❤️',
                t('keskisyke'),
                w.hrAvg,
                '',
                () => ask(
                  t('Keskisyke (lyöntiä/min)'),
                  w.hrAvg,
                  (v) {
                    keepBelt(w);
                    w.hrAvg = v;
                    w.hrSource = hrSourceAfterEdit(w, v);
                  },
                  def: 130,
                  max: 250,
                ),
              ),
              const SizedBox(width: 6),
              box(
                '💓',
                t('maksimisyke'),
                w.hrMax,
                '',
                () => ask(
                  t('Maksimisyke (lyöntiä/min)'),
                  w.hrMax,
                  (v) {
                    keepBelt(w);
                    w.hrMax = v;
                    w.hrSource = hrSourceAfterEdit(w, v);
                  },
                  def: 170,
                  max: 250,
                ),
              ),
              // Askeleet: kävelylajeissa aina (myös käsin); juoksussa vain, kun ne tulivat Health Connectista.
              if ((sportOf(w.activity)?.steps ?? false) && (!isRun(w.activity) || w.steps != null)) ...[
                const SizedBox(width: 6),
                box(
                  '👣',
                  t('askeleet'),
                  w.steps,
                  '',
                  () => ask(t('Askeleet'), w.steps, (v) => w.steps = v, def: 5000, max: 200000),
                ),
              ],
            ],
          ),
        ),
        // Tällä kerralla Health Connectista haetut tiedot: näkyvä merkintä kortin alla.
        if (w.healthSource != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Icon(Icons.favorite, size: 14, color: greenText(context)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    w.healthSource!.isEmpty
                        ? t('Tiedot haettu Health Connectista')
                        : t('Tiedot haettu Health Connectista ({0})', [w.healthSource!]),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: greenText(context)),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(switch ((withDuration, !kIsWeb && defaultTargetPlatform == TargetPlatform.android)) {
            (true, true) => t(
              'Hae Health Connectista tai napauta ja kirjoita arvo kellosta. Kellon kesto korvaa sovelluksen '
              'ajastimen. 0 tyhjentää.',
            ),
            (false, true) => t('Hae Health Connectista tai napauta ja kirjoita arvo kellosta. 0 tyhjentää.'),
            (true, false) => t(
              'Napauta ja kirjoita arvo kellosta. Kellon kesto korvaa sovelluksen ajastimen. 0 tyhjentää.',
            ),
            (false, false) => t('Napauta ja kirjoita arvo kellosta. 0 tyhjentää.'),
          }, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
        ),
      ],
    );
  }
}

/// Sykevyön alkuperäisten tietojen palautus: näkyy vain, kun nykyiset eroavat vyön mittaamista (käyttäjä 27.12.).
class BeltRestoreRow extends StatelessWidget {
  final Workout w;
  final Future<void> Function() onChanged;

  /// Treeni, johon Kumoa vaikuttaa: tallennus vaihtaa varaston treenin kopioon, eikä [w] ole enää se, joka tallentuu.
  /// null = treeni on poistettu sillä välin.
  final Workout? Function()? current;
  const BeltRestoreRow(this.w, {super.key, required this.onChanged, this.current});

  @override
  Widget build(BuildContext context) {
    final b = w.belt;
    if (b == null || !canRestoreBelt(w)) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        child: ListTile(
          key: const ValueKey('beltRestore'),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: IconTile(Icons.settings_backup_restore, blueText(context), size: 38),
          title: WordFit(t('Palauta sykevyön tiedot')),
          subtitle: WordFit(
            t('Vyö mittasi: {0}', [
              [
                t('ka {0} · max {1}', [b.hrAvg ?? '–', b.hrMax ?? '–']),
                if (b.kcal != null) '${b.kcal}\u00A0kcal',
              ].join(' · '),
            ]),
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          onTap: () async {
            if (!canRestoreBelt(w)) return; // nopea toinen napautus
            final messenger = ScaffoldMessenger.of(context);
            final before = HcSnapshot(w);
            restoreBelt(w);
            await onChanged();
            messenger.showSnackBar(
              SnackBar(
                content: Text(t('Sykevyön tiedot palautettu')),
                persist: false,
                duration: const Duration(seconds: 6),
                action: SnackBarAction(
                  label: t('Kumoa'),
                  onPressed: () async {
                    final now = current == null ? w : current!();
                    if (now == null) return;
                    before.restore(now);
                    await onChanged();
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Sykkeen lähde, kun keski- tai maksimisyke on juuri muutettu käsin arvoon [v] (null = tyhjennetty). Tyhjennys ei tee
/// jäljelle jäävästä arvosta tai käyrästä käsin kirjattua; kun mitään ei jää, lähdettäkään ei ole (yötesti 21.11.).
String? hrSourceAfterEdit(Workout w, int? v) {
  if (v != null) return 'käsin';
  if (w.hrAvg != null || w.hrMax != null) return w.hrSource;
  return w.hrSeries != null && w.hrSource != 'käsin' ? w.hrSource : null;
}

/// Lyhyt rivi tuloksiin ja jakoon: "❤️ 142 / 178 · 🔥 520 kcal".
String? watchLine(Workout w) {
  final parts = [
    if (w.hrAvg != null || w.hrMax != null) '❤️ ${w.hrAvg ?? '–'} / ${w.hrMax ?? '–'}',
    if (w.kcal != null) t('🔥 {0} kcal', [w.kcal]),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// Kysytäänkö omat tiedot kellon sykkeen haun jälkeen: käyrä tuli, mutta syntymävuotta tai omaa maksimia ei ole,
/// eikä tällä laitteella ole kysytty ennen (Ei nyt -valinta muistetaan; kortin Lisää tiedot -painike jää).
bool shouldAskHrProfile(Workout w) =>
    w.hrSeries != null && settings.birthYear == null && settings.maxHr == null && !settings.hrProfileAsked;
