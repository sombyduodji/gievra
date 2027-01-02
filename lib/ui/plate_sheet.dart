import 'package:flutter/material.dart';

import '../app_state.dart';
import '../exercises.dart';
import '../l10n.dart';
import '../models.dart';
import '../plates.dart';
import '../theme.dart';
import 'choice_cards.dart';
import 'landscape.dart';
import 'widgets.dart';

// Levylaskuri: tankoliikkeen painon alla levyt puolta kohden; napautus avaa kuvan ja omat levyt.

/// Tangon paino liikkeelle: liikkeen oma (asetettu levylaskurista), muuten hex barin tai tavallisen tangon oletus.
/// Null = hex bar -liike ilman asetettua painoa (ei levylaskuria).
double? barFor(String? exercise, {bool hex = false}) =>
    (exercise == null ? null : settings.exerciseBars[exercise]) ?? (hex ? settings.hexBarKg : settings.barKg);

/// Levyt tekstinä: "25 + 15 + 1,25".
String platesText(List<double> ps) => ps.map(fmtNum).join(' + ');

/// Levyrivi painokentän alle (vain tankoliikkeissä). Napautus avaa levylaskurin.
class PlateLine extends StatelessWidget {
  final double kg;
  final ValueChanged<double>? onPick;

  /// Hex bar -liike: tangon paino asetuksesta Hex bar (pakollinen; ilman sitä riviä ei näytetä).
  final bool hex;

  /// Liike, jolle voi olla oma tanko (käyttäjä 18.11.).
  final String? exercise;
  const PlateLine({super.key, required this.kg, this.onPick, this.hex = false, this.exercise});

  // Tangon tai levyjen vaihto levylaskurissa päivittää rivin heti (muokkausikkunassa vanha luku jäi näkyviin, 2.1.2027).
  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: settings, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    // Yli kirjauksen ylärajan vain virheellisestä tiedostosta: levyjen laskenta voisi viedä koko muistin.
    if (kg > 1000) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final barKg = barFor(exercise, hex: hex) ?? settings.barKg;
    final (ps, rest) = platesPerSide(kg, barKg, settings.plates);
    final String text;
    if (kg < barKg) {
      text = t('Kevyempi kuin tanko ({0} kg)', [fmtNum(barKg)]);
    } else if (ps.isEmpty && rest == 0) {
      text = t('Pelkkä tanko');
    } else {
      final side = platesText(ps.isEmpty ? const [0] : ps);
      text = t('Levyt / puoli: {0}', [side]) + (rest > 0 ? ' · ${t('ei tarkalleen')}' : '');
    }
    return Center(
      child: TextButton.icon(
        onPressed: () => showPlateSheet(context, kg: kg, onPick: onPick, hex: hex, exercise: exercise),
        icon: const Icon(Icons.fitness_center, size: 16),
        label: Text(text, style: TextStyle(fontSize: 13, color: rest > 0 ? cs.error : null)),
      ),
    );
  }
}

/// Levylaskuri. [kg] null = vain omien levyjen ja tangon valinta (asetuksista). [onPick]: valittu lähin
/// mahdollinen paino takaisin kirjaukseen.
Future<void> showPlateSheet(
  BuildContext context, {
  double? kg,
  ValueChanged<double>? onPick,
  bool hex = false,
  String? exercise,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (_) => ListenableBuilder(
    listenable: settings,
    builder: (context, _) => _PlateSheet(kg: kg, onPick: onPick, hex: hex, exercise: exercise),
  ),
);

class _PlateSheet extends StatelessWidget {
  final double? kg;
  final ValueChanged<double>? onPick;
  final bool hex;
  final String? exercise;
  const _PlateSheet({this.kg, this.onPick, this.hex = false, this.exercise});

  @override
  Widget build(BuildContext context) {
    final kg = this.kg;
    final own = settings.plates;
    final ex = exercise;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(
              Icons.fitness_center,
              redText(context),
              t('Levylaskuri'),
              sub: ex == null ? null : exerciseLabel(ex),
            ),
            if (kg != null) ...[
              _Result(
                kg: kg,
                bar: barFor(ex, hex: hex) ?? settings.barKg,
                hex: hex,
                onPick: onPick,
              ),
              const SizedBox(height: 12),
            ],
            // Liikkeen oma tanko (käyttäjä 18.11.: esim. ranteen koukistus 10 kg:n tangolla). Kirjatut sarjat ovat
            // kokonaispainoja, joten vaihto ei muuta aiempia treenejä.
            if (ex != null) ...[_ExerciseBarPicker(exercise: ex, hex: hex), const SizedBox(height: 12)],
            _Section(
              icon: Icons.album_outlined,
              color: blueText(context),
              title: t('Omat levyt (kg)'),
              sub: t('Laskuri käyttää vain valittuja levyjä, pareittain.'),
              child: PickGrid(
                exclusive: false,
                picks: [
                  for (final p in plateCatalog)
                    Pick(
                      key: ValueKey('plate_${fmtNum(p)}'),
                      label: fmtNum(p),
                      art: PlateArt(plateArtSize(p), plateColor(p)),
                      selected: own.contains(p),
                      onTap: () {
                        final next = [...own.where((x) => x != p), if (!own.contains(p)) p];
                        if (next.isNotEmpty) settings.setPlates(next, settings.barKg);
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _Section(
              icon: Icons.fitness_center,
              color: redText(context),
              title: ex == null ? t('Tanko (kg)') : t('Oletustanko (kg)'),
              child: PickGrid(
                artHeight: 26,
                picks: [
                  for (final b in const [20.0, 15.0, 10.0, 7.0])
                    Pick(
                      key: ValueKey('bar_${fmtNum(b)}'),
                      label: fmtNum(b),
                      art: BarArt(width: _barWidth(b)),
                      selected: settings.barKg == b,
                      onTap: () => settings.setPlates(own, b),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const HexBarPicker(),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              onPressed: () => Navigator.pop(context),
              child: Text(t('Valmis')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tangon kuvan pituus painon mukaan: 20 kg pisin.
double _barWidth(double kg) => 30 + 1.4 * kg.clamp(5, 25);

/// Valintaryhmä omassa kortissaan: otsikko, selite ja vaihtoehdot kuvina (kuten asetuksissa).
class _Section extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? sub;
  final Widget child;
  const _Section({required this.icon, required this.color, required this.title, this.sub, required this.child});

  @override
  Widget build(BuildContext context) => CardGroup(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
    children: [
      SettingHead(icon, color, title, padding: EdgeInsets.zero),
      const SizedBox(height: 10),
      if (sub != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(sub!, style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ),
      child,
    ],
  );
}

/// Tulos: paino ja levytanko tunturimaiseman edessä, alla levyt puolta kohden.
class _Result extends StatelessWidget {
  final double kg, bar;
  final bool hex;
  final ValueChanged<double>? onPick;
  const _Result({required this.kg, required this.bar, required this.hex, this.onPick});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (ps, rest) = platesPerSide(kg, bar, settings.plates);
    final near = loadableTotal(kg, bar, settings.plates);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              const Positioned.fill(child: Landscape(low: true, bell: false)),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  children: [
                    Text(
                      '${fmtNum(kg)} kg',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: Landscape.ink(context)),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 96,
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ExcludeSemantics(child: _BarPicture(plates: ps)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  kg < bar
                      ? t('Kevyempi kuin tanko ({0} kg)', [fmtNum(bar)])
                      : kg == bar
                      ? t('Pelkkä tanko')
                      : t('Levyt / puoli: {0}', [
                          platesText(ps.isEmpty ? const [0] : ps),
                        ]),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                if (kg > bar) ...[
                  const SizedBox(height: 2),
                  Text(
                    hex
                        ? t('{0} kg / puoli + hex bar {1} kg', [fmtNum((kg - bar) / 2), fmtNum(bar)])
                        : t('{0} kg / puoli + tanko {1} kg', [fmtNum((kg - bar) / 2), fmtNum(bar)]),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                  ),
                ],
                if (rest > 0 && kg > bar) ...[
                  const SizedBox(height: 10),
                  Text(
                    t('Omilla levyillä ei saa tarkalleen. Lähin: {0} kg.', [fmtNum(near)]),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: redText(context)),
                  ),
                  if (onPick != null) ...[
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: () {
                        onPick!(near);
                        Navigator.pop(context);
                      },
                      child: Text(t('Käytä {0} kg', [fmtNum(near)])),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Koko levytanko: samat levyt molemmissa päissä, korkeus ja väri painon mukaan, lukitsimet ulompana.
class _BarPicture extends StatelessWidget {
  final List<double> plates;
  const _BarPicture({required this.plates});

  static double _height(double p) => switch (p) {
    >= 15 => 92,
    >= 10 => 80,
    >= 5 => 62,
    >= 2 => 48,
    _ => 38,
  };

  @override
  Widget build(BuildContext context) {
    final night = Theme.of(context).brightness == Brightness.dark;
    final steel = night ? const [Color(0xFFE3E8F0), Color(0xFF8E99AC)] : const [Color(0xFF7C889B), Color(0xFF3A4252)];
    Widget metal(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(2),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: steel),
      ),
    );
    Widget plate(double p) {
      final c = plateColor(p);
      return Container(
        width: p >= 10 ? 17 : 11,
        height: _height(p),
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.white.withValues(alpha: .7)),
          gradient: LinearGradient(
            colors: [Color.lerp(c, Colors.white, .25)!, c, Color.lerp(c, Colors.black, .2)!],
            stops: const [0, .45, 1],
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        metal(20, 10),
        if (plates.isNotEmpty) metal(7, 20),
        for (final p in plates.reversed) plate(p),
        metal(6, 26),
        metal(104, 6),
        metal(6, 26),
        for (final p in plates) plate(p),
        if (plates.isNotEmpty) metal(7, 20),
        metal(20, 10),
      ],
    );
  }
}

/// Hex barin paino (käyttäjä 18.11.): hex barit painavat mitä tahansa, joten paino asetetaan itse. Ilman sitä
/// hex bar -liikkeissä ei ole levylaskuria eikä tangon painoa valmiina.
class HexBarPicker extends StatelessWidget {
  const HexBarPicker({super.key});

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: settings, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final cur = settings.hexBarKg;
    const common = [20.0, 22.0, 25.0, 27.0, 30.0];
    final other = cur != null && !common.contains(cur);
    return _Section(
      icon: Icons.hexagon_outlined,
      color: greenText(context),
      title: t('Hex bar (kg)'),
      sub: t(
        'Kuusikulmatanko: punnitse tai katso tangosta. Ilman painoa levylaskuri ei ole käytössä hex bar -liikkeissä.',
      ),
      child: PickGrid(
        columns: bigText(context) ? 3 : 4,
        artHeight: 28,
        picks: [
          Pick(
            key: const ValueKey('hexBarNone'),
            label: t('Ei asetettu'),
            art: const _SmallIcon(Icons.block),
            selected: cur == null,
            onTap: () => settings.setHexBarKg(null),
          ),
          for (final b in common)
            Pick(
              key: ValueKey('hexBar_${fmtNum(b)}'),
              label: fmtNum(b),
              art: const BarArt(hex: true),
              selected: cur == b,
              onTap: () => settings.setHexBarKg(b),
            ),
          Pick(
            key: const ValueKey('hexBarOther'),
            label: other ? fmtNum(cur) : t('Muu…'),
            art: other ? const BarArt(hex: true) : const _SmallIcon(Icons.edit_outlined),
            selected: other,
            onTap: () async {
              final v = await askNumber(context, t('Hex bar (kg)'), cur ?? 25, min: 5, max: 60);
              if (v != null) settings.setHexBarKg(v);
            },
          ),
        ],
      ),
    );
  }
}

class _SmallIcon extends StatelessWidget {
  final IconData icon;
  const _SmallIcon(this.icon);

  @override
  Widget build(BuildContext context) => Icon(icon, size: 24, color: Theme.of(context).colorScheme.onSurfaceVariant);
}

/// Tämän liikkeen tanko: oletus (asetuksista) tai oma paino, joka muistetaan liikkeelle.
class _ExerciseBarPicker extends StatelessWidget {
  final String exercise;
  final bool hex;
  const _ExerciseBarPicker({required this.exercise, required this.hex});

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: settings, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final own = settings.exerciseBars[exercise];
    final def = hex ? settings.hexBarKg : settings.barKg;
    final choices = hex ? const [20.0, 22.0, 25.0, 27.0, 30.0] : const [20.0, 15.0, 10.0, 7.0];
    final other = own != null && !choices.contains(own);
    Widget art(double kg) => hex ? const BarArt(hex: true) : BarArt(width: _barWidth(kg));
    return _Section(
      icon: Icons.push_pin_outlined,
      color: yellowText(context),
      title: t('Tämän liikkeen tanko (kg)'),
      sub: t(
        'Muistetaan tälle liikkeelle. Kirjatut sarjat ovat kokonaispainoja, joten vaihto ei muuta aiempia treenejä.',
      ),
      child: PickGrid(
        columns: hex && !bigText(context) ? 4 : 3,
        artHeight: 28,
        picks: [
          Pick(
            key: const ValueKey('exerciseBarDefault'),
            label: def == null ? t('Oletus (ei asetettu)') : t('Oletus ({0})', [fmtNum(def)]),
            art: const _SmallIcon(Icons.settings_outlined),
            selected: own == null,
            onTap: () => settings.setExerciseBar(exercise, null),
          ),
          for (final b in choices)
            Pick(
              key: ValueKey('exerciseBar_${fmtNum(b)}'),
              label: fmtNum(b),
              art: art(b),
              selected: own == b,
              onTap: () => settings.setExerciseBar(exercise, b),
            ),
          Pick(
            key: const ValueKey('exerciseBarOther'),
            label: other ? fmtNum(own) : t('Muu…'),
            art: other ? art(own) : const _SmallIcon(Icons.edit_outlined),
            selected: other,
            onTap: () async {
              final v = await askNumber(context, t('Tämän liikkeen tanko (kg)'), own ?? def ?? 20, min: 1, max: 60);
              if (v != null) settings.setExerciseBar(exercise, v);
            },
          ),
        ],
      ),
    );
  }
}
