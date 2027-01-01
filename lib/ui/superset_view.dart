import 'package:flutter/material.dart';

import '../exercises.dart';
import '../l10n.dart';
import '../models.dart';
import '../program.dart' show Target;
import '../rest.dart';
import '../superset.dart';
import '../theme.dart';
import 'choice_cards.dart';
import 'landscape.dart';
import 'picker.dart';
import 'rest_banner.dart';
import 'set_logger.dart';
import 'widgets.dart';

// Supersarja yhdellä sivulla (käyttäjä 1.1.2027, luonnos B): vuorossa oleva liike auki, muut pieninä riveinä.
// Tallennus avaa seuraavan liikkeen samalla sivulla.

/// "Supersarja A" tai kolmella ja useammalla liikkeellä "Kiertoharjoittelu A".
String supersetTitle(Workout w, List<String> g) {
  final label = supersetLabel(w, g.first);
  final letter = label.isEmpty ? '' : label.substring(0, 1);
  return g.length > 2 ? t('Kiertoharjoittelu {0}', [letter]) : t('Supersarja {0}', [letter]);
}

/// "kierros 2 / 3"; ilman ohjelmaa "kierros 2".
String supersetRoundText(Workout w, List<String> g, int? Function(String) planned) {
  final round = supersetRound(w, g, planned: planned);
  final rounds = g.map(planned).whereType<int>().fold<int>(0, (a, b) => a > b ? a : b);
  return rounds > 0 ? t('kierros {0} / {1}', [round, rounds]) : t('kierros {0}', [round]);
}

/// Sarjapisteet: täytetty = tehty sarja, keltainen reuna = vuorossa.
class SetDots extends StatelessWidget {
  final int done, total;
  final Color color;
  final bool now;
  const SetDots({super.key, required this.done, required this.total, required this.color, this.now = false});

  @override
  Widget build(BuildContext context) {
    final n = total.clamp(0, 6);
    if (n == 0) return const SizedBox.shrink();
    final off = Theme.of(context).colorScheme.outlineVariant;
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < n; i++)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < done ? color : null,
                  border: i < done ? null : Border.all(color: now && i == done ? Sami.yellow : off, width: 1.5),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Liikkeen tunnus ryhmässä ("A1"): vuorossa keltainen, kierroksen osuus tehty = vihreä ✓.
class SupersetBadge extends StatelessWidget {
  final String label;
  final bool now, done;
  const SupersetBadge(this.label, {super.key, this.now = false, this.done = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: now
            ? Sami.yellow
            : done
            ? Sami.green.withValues(alpha: .25)
            : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(11),
      ),
      child: done && !now
          ? Icon(Icons.check, size: 20, color: greenText(context), semanticLabel: label)
          : Padding(
              padding: const EdgeInsets.all(4),
              child: FittedBox(
                child: Text(
                  label,
                  style: TextStyle(fontWeight: FontWeight.w800, color: now ? Colors.black : cs.onSurface),
                ),
              ),
            ),
    );
  }
}

/// Liikkeen rivi: tunnus, nimi, sarjat tai tuleva sarja ja pisteet. Sama rivi kirjaussivulla ja treenin kortissa.
class SupersetRow extends StatelessWidget {
  final Workout w;
  final List<String> group;
  final String name;
  final int? Function(String) planned;
  final bool now;
  final String? sub;
  final VoidCallback? onTap, onLongPress, onEdit;
  const SupersetRow({
    super.key,
    required this.w,
    required this.group,
    required this.name,
    required this.planned,
    this.now = false,
    this.sub,
    this.onTap,
    this.onLongPress,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final n = supersetCount(w, name);
    final all = supersetCurrent(w, group, planned: planned) == null;
    final done = n > 0 && (all || n >= supersetRound(w, group, planned: planned) || supersetDone(w, name, planned));
    final dots = SetDots(done: n, total: planned(name) ?? n + (now ? 1 : 0), color: greenText(context), now: now);
    // Suuri teksti: pisteet nimen alle, ettei nimi kutistu kapeaan väliin.
    final below = MediaQuery.textScalerOf(context).scale(10) > 12.5;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: EdgeInsets.fromLTRB(10, 8, onEdit == null ? 8 : 0, 8),
          child: Row(
            children: [
              SupersetBadge(supersetLabel(w, name), now: now, done: done),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExName(
                      name,
                      style: TextStyle(fontSize: now ? 16 : 15, fontWeight: FontWeight.w700),
                    ),
                    if (sub != null) Text(sub!, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                    if (below) Padding(padding: const EdgeInsets.only(top: 4), child: dots),
                  ],
                ),
              ),
              if (!below) ...[const SizedBox(width: 6), dots],
              if (onEdit != null)
                IconButton(
                  tooltip: t('Korjaa sarja {0}', [w.exercises.firstWhere((e) => e.name == name).workSets.length]),
                  icon: Icon(Icons.edit, size: 18, color: cs.onSurfaceVariant),
                  onPressed: onEdit,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kirjaussivun (SetLoggerScreen) yhteys supersarjaan.
abstract class SupersetHost {
  Workout get w;
  List<String> get group;
  int? planned(String name);

  /// Viimeisin tallennus koko ryhmässä: tuplanapautus ei tallenna sarjaa juuri auenneeseen liikkeeseen.
  DateTime? lastSave;
  void select(String name);

  /// Siirtyy tallennetun sarjan jälkeen vuorossa olevaan; null = kaikki kierrokset tehty.
  void saved(String? next);
  void markDone(String name);
  void finish();
  Future<void> add();
  Future<void> swap(String from, ExerciseSwap to);
  List<Widget> rows(BuildContext context, Iterable<String> names);
}

class SupersetScreen extends StatefulWidget {
  final Workout workout;
  final List<String> group;

  /// Avattava liike; null = valmis-näkymä.
  final String? start;
  final Future<void> Function() onSave;
  final Target? Function(String) targetOf;
  final String? Function(String) noteOf;
  final int? Function(String) planned;

  /// Treenin liikkeet, joita voi vielä lisätä ryhmään.
  final List<String> Function() names;

  /// Vammatilan vaihto: alkuperäinen pois tästä treenistä.
  final void Function(String from) onSwapped;
  const SupersetScreen({
    super.key,
    required this.workout,
    required this.group,
    required this.start,
    required this.onSave,
    required this.targetOf,
    required this.noteOf,
    required this.planned,
    required this.names,
    required this.onSwapped,
  });

  @override
  State<SupersetScreen> createState() => _SupersetScreenState();
}

class _SupersetScreenState extends State<SupersetScreen> implements SupersetHost {
  @override
  Workout get w => widget.workout;
  @override
  List<String> get group => widget.group;
  @override
  DateTime? lastSave;

  /// Auki oleva liike; null = supersarja valmis.
  late String? _open = widget.start;
  final _first = <String, SetEntry?>{};

  @override
  int? planned(String name) => supersetPlan(group, widget.planned)(name);

  ExerciseEntry? _entry(String n) => w.exercises.where((e) => e.name == n).firstOrNull;

  @override
  void select(String name) => setState(() => _open = name);

  @override
  void saved(String? next) => setState(() => _open = next);

  void _next() => setState(() => _open = supersetCurrent(w, group, planned: planned));

  @override
  void markDone(String name) {
    w.doneMoves.add(name);
    _next();
    widget.onSave();
  }

  @override
  void finish() {
    w.doneMoves.addAll(group);
    if (rest.running && group.contains(rest.exercise)) rest.stop();
    setState(() => _open = null);
    widget.onSave();
  }

  void _moreRounds() {
    w.doneMoves.removeAll(group);
    // Kesken lopetettu jatkuu siitä, mihin jäi; täydet kierrokset saavat yhden lisää.
    if (supersetCurrent(w, group, planned: planned) == null) addSupersetRound(group);
    _next();
    widget.onSave();
  }

  @override
  Future<void> add() async {
    final picked = await showSupersetSheet(
      context,
      title: t('Lisää supersarjaan'),
      fixed: group,
      free: () => widget.names().where((n) => supersetOf(w, n) == null).toList(),
    );
    if (picked == null || !mounted) return;
    setState(() => group.addAll(picked.where((n) => supersetOf(w, n) == null)));
    await widget.onSave();
  }

  @override
  Future<void> swap(String from, ExerciseSwap s) async {
    final to =
        s.to ??
        await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const ExercisePickerScreen()));
    if (to == null || to == from || !mounted) return;
    widget.onSwapped(from);
    w.exercises.removeWhere((e) => e.name == from && e.sets.isEmpty);
    final other = supersetOf(w, to);
    final i = group.indexOf(from);
    if (other == null) {
      group[i] = to;
    } else {
      group.removeAt(i); // korvaaja on jo supersarjassa
    }
    await widget.onSave();
    if (!mounted) return;
    if (group.length < 2) {
      w.supersets.remove(group);
      Navigator.pop(context);
      return;
    }
    if (other == null) {
      select(to);
    } else {
      _next();
    }
  }

  Future<void> _editLast(String n) async {
    final e = _entry(n);
    if (e == null || e.workSets.isEmpty) return;
    final changed = await editSavedSet(context, e, e.sets.lastIndexWhere((s) => !s.warmup), w.date, w.session);
    if (!changed) return;
    if (mounted) setState(() {});
    await widget.onSave();
  }

  /// Seuraava sarja samoin kuin kirjauskortti sen esitäyttää.
  SetEntry? _upcoming(String n) {
    final prev = lastMainSet(_entry(n));
    if (prev != null) return prev;
    return _first.putIfAbsent(n, () {
      final s = startSet(n, w.date, w.session, widget.targetOf(n));
      return s == null ? null : SetEntry(s.kg, s.reps);
    });
  }

  String _sub(String n) {
    final sets = _entry(n)?.workSets ?? const <SetEntry>[];
    final current = supersetCurrent(w, group, planned: planned);
    final doneNow =
        current == null ||
        supersetDone(w, n, planned) ||
        supersetCount(w, n) >= supersetRound(w, group, planned: planned);
    if (doneNow) return sets.isEmpty ? t('ei vielä sarjoja') : fmtSetsUnit(n, sets);
    final next = _upcoming(n);
    return next == null
        ? widget.targetOf(n)?.text ?? t('ei vielä sarjoja')
        : t('Seuraavaksi: {0}', [fmtSetHand(n, next)]);
  }

  @override
  List<Widget> rows(BuildContext context, Iterable<String> names) {
    final cs = Theme.of(context).colorScheme;
    return [
      for (final n in names)
        Container(
          key: ValueKey('superset_$n'),
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cs.outlineVariant.withValues(alpha: .6)),
          ),
          child: SupersetRow(
            w: w,
            group: group,
            name: n,
            planned: planned,
            sub: _sub(n),
            onTap: () => rest.justClosed ? null : select(n),
            onEdit: (_entry(n)?.workSets ?? const []).isEmpty ? null : () => _editLast(n),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final n = _open;
    if (n != null) {
      var e = _entry(n);
      if (e == null) w.exercises.add(e = ExerciseEntry(n));
      return SetLoggerScreen(
        key: ValueKey('logger_$n'),
        date: w.date,
        session: w.session,
        entry: e,
        onChanged: widget.onSave,
        target: widget.targetOf(n),
        note: widget.noteOf(n),
        host: this,
      );
    }
    final sets = group.fold<int>(0, (a, x) => a + (_entry(x)?.workSets.length ?? 0));
    return Scaffold(
      appBar: LandscapeBar(tint: Sami.red, title: BarTitle(Text(supersetTitle(w, group)))),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MediaQuery.removePadding(context: context, removeBottom: true, child: const RestBanner()),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
              child: OutlinedButton.icon(
                key: const ValueKey('supersetBack'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                  foregroundColor: greenText(context),
                  side: BorderSide(color: greenText(context), width: 2),
                ),
                // Viimeisen sarjan tuplanapautus ei sulje sivua.
                onPressed: () => rest.justClosed || savedJustNow(lastSave) ? null : Navigator.pop(context),
                icon: const Icon(Icons.check),
                label: Text(
                  t('Takaisin treeniin'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
        children: [
          Container(
            key: const ValueKey('supersetDone'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: greenText(context), width: 2),
            ),
            child: Column(
              children: [
                Icon(Icons.check_rounded, color: greenText(context), size: 36),
                const SizedBox(height: 4),
                Text(
                  t('{0} valmis', [supersetTitle(w, group)]),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                Text(
                  setsLabel(sets),
                  style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          ...rows(context, group),
          OutlinedButton.icon(
            key: const ValueKey('supersetMore'),
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
            onPressed: () => savedJustNow(lastSave) ? null : _moreRounds(),
            icon: const Icon(Icons.add),
            label: Text(t('Yksi kierros lisää')),
          ),
        ],
      ),
    );
  }
}

/// Supersarjan liikkeiden valinta napautusjärjestyksessä. [fixed]: jo mukana olevat (lisäys ryhmään).
/// [groups] ja [onUnlink]: nykyiset supersarjat ja niiden purku. Palauttaa valitut, null = peruttu.
Future<List<String>?> showSupersetSheet(
  BuildContext context, {
  required String title,
  required List<String> Function() free,
  List<String> fixed = const [],
  List<List<String>> Function()? groups,
  void Function(List<String>)? onUnlink,
}) => showModalBottomSheet<List<String>>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (_) => _SupersetSheet(title: title, free: free, fixed: [...fixed], groups: groups, onUnlink: onUnlink),
);

class _SupersetSheet extends StatefulWidget {
  final String title;
  final List<String> Function() free;
  final List<String> fixed;
  final List<List<String>> Function()? groups;
  final void Function(List<String>)? onUnlink;
  const _SupersetSheet({required this.title, required this.free, required this.fixed, this.groups, this.onUnlink});
  @override
  State<_SupersetSheet> createState() => _SupersetSheetState();
}

class _SupersetSheetState extends State<_SupersetSheet> {
  final _picked = <String>[];
  final _added = <String>[];

  Future<void> _addNew() async {
    final n = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const ExercisePickerScreen()));
    if (n == null || !mounted || widget.fixed.contains(n) || _picked.contains(n)) return;
    // Liike, joka on jo toisessa supersarjassa, ei voi olla kahdessa.
    if (widget.groups?.call().any((g) => g.contains(n)) ?? false) return;
    setState(() {
      if (!widget.free().contains(n)) _added.add(n);
      _picked.add(n);
    });
  }

  Widget _tile(String n, int? no, VoidCallback? onTap) {
    final cs = Theme.of(context).colorScheme;
    final on = no != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: on,
        button: onTap != null,
        child: Material(
          color: on ? Sami.yellow.withValues(alpha: .12) : cs.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: on ? Sami.yellow : cs.outlineVariant, width: on ? 2 : 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  SupersetBadge(on ? '$no' : ' ', now: on),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ExName(
                      n,
                      style: TextStyle(fontSize: 15, fontWeight: on ? FontWeight.w700 : FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final groups = widget.groups?.call() ?? const <List<String>>[];
    final names = {...widget.free(), ..._added}.toList();
    final total = widget.fixed.length + _picked.length;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SheetHead(
                      Icons.link,
                      blueText(context),
                      widget.title,
                      sub: t(
                        'Valitut liikkeet tehdään vuorotellen valintajärjestyksessä, tauko vasta kierroksen jälkeen.',
                      ),
                    ),
                    for (final g in groups)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Icon(Icons.link, size: 18, color: redText(context)),
                            const SizedBox(width: 8),
                            Expanded(child: Text(g.map(exerciseDisplay).join(' → '))),
                            IconButton(
                              tooltip: t('Pura supersarja'),
                              icon: Icon(Icons.link_off, color: cs.onSurfaceVariant),
                              onPressed: () => setState(() => widget.onUnlink?.call(g)),
                            ),
                          ],
                        ),
                      ),
                    if (groups.isNotEmpty) const Divider(height: 20),
                    for (final (i, n) in widget.fixed.indexed) _tile(n, i + 1, null),
                    for (final n in names)
                      _tile(
                        n,
                        _picked.contains(n) ? widget.fixed.length + _picked.indexOf(n) + 1 : null,
                        () => setState(() => _picked.contains(n) ? _picked.remove(n) : _picked.add(n)),
                      ),
                    OutlinedButton.icon(
                      key: const ValueKey('supersetAddNew'),
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                      onPressed: _addNew,
                      icon: const Icon(Icons.add),
                      label: Text(t('Lisää liike')),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('supersetCombine'),
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
              onPressed: _picked.isEmpty || total < 2 ? null : () => Navigator.pop(context, _picked),
              child: Text(t('Yhdistä ({0})', [total])),
            ),
          ],
        ),
      ),
    );
  }
}
