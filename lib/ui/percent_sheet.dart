import 'package:flutter/material.dart';

import '../exercises.dart';
import '../l10n.dart';
import '../models.dart';
import '../progression.dart';
import '../rest.dart';
import '../theme.dart';
import 'choice_cards.dart';
import 'landscape.dart';
import 'widgets.dart';

// Prosenttilaskuri: painot prosentteina arvioidusta maksimista (e1RM). Napautus valitsee painon kirjaukseen.

/// Arvioitu maksimi laskurille: viimeisten 4 viikon työmaksimi (tai ohjelman maksimi), muuten paras koskaan.
double? estimatedMax(String exercise, DateTime date) {
  final w = workingE1rm(exercise, date);
  if (w != null && w > 0) return w;
  final b = bestE1rmBefore(exercise, addDays(date, 1));
  return b > 0 ? b : null;
}

/// Toistot, jotka yleensä onnistuvat painolla [pct] maksimista (Epleyn kaava käänteisenä), ~1–15.
int? repsAt(double pct) {
  if (pct >= 1) return 1;
  final r = (30 * (1 / pct - 1)).round();
  return r < 1 || r > 15 ? null : r;
}

double _round(double kg, double step) => (kg / step).round() * step;

Future<void> showPercentSheet(
  BuildContext context, {
  required String exercise,
  required DateTime date,
  ValueChanged<double>? onPick,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (_) => _PercentSheet(exercise: exercise, date: date, onPick: onPick),
);

class _PercentSheet extends StatefulWidget {
  final String exercise;
  final DateTime date;
  final ValueChanged<double>? onPick;
  const _PercentSheet({required this.exercise, required this.date, this.onPick});
  @override
  State<_PercentSheet> createState() => _PercentSheetState();
}

class _PercentSheetState extends State<_PercentSheet> {
  late final double? _estimate = estimatedMax(widget.exercise, widget.date);
  late double _max = _round(_estimate ?? 60, stepFor(widget.exercise));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sub = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
    final step = stepFor(widget.exercise);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .75,
      maxChildSize: .95,
      builder: (_, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          SheetHead(Icons.percent, redText(context), t('Prosenttia maksimista'), sub: exerciseLabel(widget.exercise)),
          SettingHead(
            Icons.emoji_events_outlined,
            yellowText(context),
            t('Arvioitu maksimi (1 toisto)'),
            padding: const EdgeInsets.only(bottom: 10),
          ),
          ValueStepper(
            label: t('Arvioitu maksimi (1 toisto)'),
            value: fmtNum(_max),
            unit: 'kg',
            onMinus: () => setState(() => _max = (_max - step).clamp(step, 1000)),
            onPlus: () => setState(() => _max = (_max + step).clamp(step, 1000)),
            onTap: () async {
              final v = await askNumber(context, t('Maksimi (kg)'), _max, min: 1, max: 1000);
              if (v != null && v > 0 && v <= 1000 && mounted) setState(() => _max = v);
            },
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _estimate == null
                  ? t('Ei vielä arviota: kirjaa sarjoja tai anna maksimi itse.')
                  : t('Arvio kirjatuista sarjoista: {0} kg. Voit muuttaa sitä tässä.', [
                      fmtNum(_estimate.roundToDouble()),
                    ]),
              style: sub,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 14),
          CardGroup(
            children: [
              for (final (i, p) in const [95, 90, 85, 80, 75, 70, 65, 60, 50].indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 14, endIndent: 14),
                _row(context, p, step),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(t('Toistomäärät ovat suuntaa antavia (Epleyn kaava). Napauta riviä käyttääksesi painoa.'), style: sub),
        ],
      ),
    );
  }

  /// Prosentti värillisenä merkkinä (raskas punainen, keskiraskas keltainen, kevyt vihreä), paino ja toistot. Jos
  /// toistot eivät mahdu painon viereen (suuri teksti, saame), ne siirtyvät sen alle.
  Widget _row(BuildContext context, int p, double step) {
    final cs = Theme.of(context).colorScheme;
    final kg = _round(_max * p / 100, step);
    final reps = repsAt(p / 100);
    final tone = p >= 85
        ? redText(context)
        : p >= 70
        ? yellowText(context)
        : greenText(context);
    return InkWell(
      onTap: widget.onPick == null
          ? null
          : () {
              widget.onPick!(kg);
              Navigator.pop(context);
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 58),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(color: tone.withValues(alpha: .14), borderRadius: BorderRadius.circular(10)),
              child: Text(
                '$p %',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: tone),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                children: [
                  Text('${fmtNum(kg)}\u00a0kg', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  if (reps != null)
                    Text(t('n. {0} toistoa', [reps]), style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            if (widget.onPick != null) Icon(Icons.chevron_right, size: 20, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
