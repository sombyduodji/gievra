import 'package:flutter/material.dart';

import '../anim/cue_lang.dart';
import '../anim/figure.dart';
import '../anim/motions.dart';
import '../exercise_names_en.dart';
import '../exercises.dart';
import '../l10n.dart';
import '../theme.dart';
import 'landscape.dart';
import 'widgets.dart';

/// Onko liikkeelle animaatio tai vinkit (liikevalitsimen ▶-painike).
bool hasExerciseGuide(String name) => exerciseMotions[name] != null || cuesFor(name).isNotEmpty;

/// Liikkeen ohje liikevalitsimesta (käyttäjä 16.11.: "animaatio, miten liike tehdään, myös liikettä valitessa"):
/// sama animaatio ja vinkit kuin sarjanäkymän ohjeessa. [pickButton]: Valitse tämä liike -painike.
/// Palauttaa true, kun liike valittiin.
Future<bool> showExerciseGuide(BuildContext context, String name, {bool pickButton = true}) async {
  final picked = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: .7,
        maxChildSize: .95,
        builder: (_, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            ExerciseGuideContent(name),
            if (pickButton) ...[
              const SizedBox(height: 14),
              FilledButton(
                key: const ValueKey('pickFromGuide'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(t('Valitse tämä liike')),
              ),
            ],
          ],
        ),
      );
    },
  );
  return picked == true;
}

/// Liikkeen nimi, animaatio tunturimaisemassa, vinkit kortissa ja huomautus: sama sisältö liikevalitsimen ja
/// sarjanäkymän ohjeessa (uusi ulkoasu 30.12.).
class ExerciseGuideContent extends StatelessWidget {
  final String name;
  const ExerciseGuideContent(this.name, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sub = TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant);
    final motion = exerciseMotions[name];
    final cues = cuesFor(name);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(exerciseLabel(name), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        if (finnishBesideSami(name) != null) Text([name, ?exerciseEnglish[name]].join(' · '), style: sub),
        if (motion != null) ...[const SizedBox(height: 10), FigureScene(motion)],
        if (cues.isNotEmpty) ...[
          SectionLabel(t('Näin teet')),
          LangNotice(
            t('Saamenkieliset vinkit on tarkistettu vain kielityökaluilla, ei natiivipuhujalla.'),
            show: isSami && healthTextLang == 'se',
          ),
          CardGroup(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            children: [
              for (final c in cues)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.check_circle, size: 18, color: greenText(context)),
                      const SizedBox(width: 10),
                      Expanded(child: Text(c, style: const TextStyle(fontSize: 14))),
                    ],
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Text(
          t(
            '⚠️ Kokeellinen: animaatio ja vinkit ovat suuntaa antavia eikä niitä ole vielä tarkistanut '
            'ammattilainen. Varmista oikea tekniikka valmentajalta tai fysioterapeutilta ennen kuin '
            'nostat raskaita painoja. Jos ohje näyttää oudolta, kerro siitä: Lisää → Ilmoita ongelmasta.',
          ),
          style: sub,
        ),
      ],
    );
  }
}

/// Liikeanimaatio kortissa, taustalla vaalennettu tunturimaisema.
class FigureScene extends StatelessWidget {
  final Motion motion;
  const FigureScene(this.motion, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = cs.brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Positioned.fill(child: Landscape(low: true, bell: false)),
          Positioned.fill(
            child: ColoredBox(
              color: (dark ? cs.surfaceContainer : cs.surfaceContainerLowest).withValues(alpha: dark ? .55 : .72),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: FigureAnimation(motion: motion, size: 220),
          ),
        ],
      ),
    );
  }
}
