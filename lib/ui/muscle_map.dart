import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../l10n.dart';
import '../models.dart' show fmtDec;
import '../theme.dart';

// Lihaskartta viikon kuormaan (käyttäjä 26.12.): keho edestä ja takaa, lihakset väritettynä samoilla luvuilla kuin
// palkit. Piirros: Ryan Graves, CC BY 4.0 (tools/body_map.py -> assets/body/body.json); lähde näkyy kuvan alla.

/// Kehon toinen puoli: ääriviivat ja lihakset piirrettävinä polkuina.
class BodySide {
  final Size size;
  final Path base;

  /// Palat piirtojärjestyksessä (osa lihaksista jää toisten alle), tyhjä nimi = ei lihasryhmää. Joka pala omana
  /// polkunaan: yhdistettynä päällekkäiset palat kumoaisivat toisensa.
  final List<(String, Path)> shapes;
  const BodySide(this.size, this.base, this.shapes);

  Set<String> get muscles => {
    for (final (m, _) in shapes)
      if (m.isNotEmpty) m,
  };

  factory BodySide.fromJson(Map<String, dynamic> j) {
    Path path(Object? d) {
      final p = Path();
      addPathData(p, d as String);
      return p;
    }

    return BodySide(
      Size((j['w'] as num).toDouble(), (j['h'] as num).toDouble()),
      path(j['base'])..fillType = PathFillType.evenOdd,
      [for (final e in j['shapes'] as List) ((e as List)[0] as String, path(e[1]))],
    );
  }

  /// Lihas kuvan kohdassa (piirroksen koordinaatit); pienin osuma-alue sormelle noin 12 yksikköä.
  String? hit(Offset o) {
    for (final r in const [0.0, 6.0, 12.0]) {
      for (final (m, p) in shapes.reversed) {
        if (m.isEmpty) continue;
        for (var k = 0; k < (r == 0 ? 1 : 8); k++) {
          if (p.contains(o + Offset.fromDirection(k * math.pi / 4, r))) return m;
        }
      }
    }
    return null;
  }
}

/// SVG-polun osajoukko, jonka tools/body_map.py kirjoittaa: absoluuttiset M, L, C ja Z.
void addPathData(Path p, String d) {
  var i = 0;
  double next() {
    while (i < d.length && d.codeUnitAt(i) == 0x20) {
      i++;
    }
    final s = i;
    if (i < d.length && d[i] == '-') i++;
    while (i < d.length) {
      final c = d.codeUnitAt(i);
      if (c != 0x2e && (c < 0x30 || c > 0x39)) break;
      i++;
    }
    return double.parse(d.substring(s, i));
  }

  while (i < d.length) {
    switch (d[i++]) {
      case 'M':
        p.moveTo(next(), next());
      case 'L':
        p.lineTo(next(), next());
      case 'C':
        p.cubicTo(next(), next(), next(), next(), next(), next());
      case 'Z':
        p.close();
      case final c:
        throw FormatException('body.json: $c');
    }
  }
}

Future<(BodySide, BodySide)>? _body;

/// Kuva luetaan kerran (ei loadString: yli 50 kt:n teksti purettaisiin erillisessä isolaatissa).
Future<(BodySide, BodySide)> loadBody() => _body ??= () async {
  final b = await rootBundle.load('assets/body/body.json');
  final j = jsonDecode(utf8.decode(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes))) as Map<String, dynamic>;
  return (BodySide.fromJson(j['front'] as Map<String, dynamic>), BodySide.fromJson(j['back'] as Map<String, dynamic>));
}();

/// Toteutuneen taso 0–3: ei yhtään, alle puolet, vähintään puolet, suunnitelma täynnä.
int doneStep(double done, double planned) => done <= 0
    ? 0
    : done >= planned - .01
    ? 3
    : done >= planned / 2
    ? 2
    : 1;

/// Suunnitellun taso 0–3 sarjoina viikossa: 0, alle 5, 5–9, vähintään 10.
int plannedStep(double sets) => sets <= 0
    ? 0
    : sets < 5
    ? 1
    : sets < 10
    ? 2
    : 3;

class MuscleMap extends StatefulWidget {
  /// Sarjat viikossa lihaksittain (pääryhmät, osat ja tietorivit).
  final Map<String, double> planned;
  final Map<String, double>? done;
  final String doneLabel;
  const MuscleMap({super.key, required this.planned, this.done, required this.doneLabel});

  @override
  State<MuscleMap> createState() => _MuscleMapState();
}

class _MuscleMapState extends State<MuscleMap> {
  (BodySide, BodySide)? _sides;
  bool _plan = false;
  String? _picked;

  @override
  void initState() {
    super.initState();
    loadBody().then((b) {
      if (mounted) setState(() => _sides = b);
    });
  }

  String _name(String m) => m == 'vatsa' ? t('keskivartalo') : t(m);
  String _num(double v) => v == v.roundToDouble() ? '${v.round()}' : fmtDec(v, 1);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final small = TextStyle(fontSize: 11, color: cs.onSurfaceVariant);
    final done = widget.done;
    final showPlan = done == null || _plan;
    final hue = showPlan ? greenText(context) : blueText(context);
    final body = Color.alphaBlend(cs.onSurfaceVariant.withValues(alpha: .12), cs.surfaceContainer);
    final none = Color.alphaBlend(cs.onSurfaceVariant.withValues(alpha: .30), cs.surfaceContainer);
    final colors = [
      none,
      for (final a in const [.35, .65, 1.0]) Color.alphaBlend(hue.withValues(alpha: a), body),
    ];
    int step(String m) {
      final p = widget.planned[m] ?? 0;
      return showPlan ? plannedStep(p) : doneStep(done[m] ?? 0, p);
    }

    Widget side(BodySide b, String label) => Expanded(
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 590 / 1137,
            child: LayoutBuilder(
              builder: (context, c) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapUp: (d) => setState(() => _picked = b.hit(d.localPosition * (b.size.height / c.maxHeight))),
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _BodyPainter(
                      b,
                      {for (final m in b.muscles) m: colors[step(m)]},
                      body,
                      cs.surfaceContainer,
                      _picked,
                      cs.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Text(label, style: small),
        ],
      ),
    );

    final picked = _picked;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (done != null)
          Wrap(
            spacing: 6,
            children: [
              for (final (v, l) in [(false, widget.doneLabel), (true, t('suunniteltu'))])
                ChoiceChip(
                  label: Text(l, style: const TextStyle(fontSize: 12), maxLines: 3, softWrap: true),
                  visualDensity: VisualDensity.compact,
                  selected: _plan == v,
                  onSelected: (_) => setState(() => _plan = v),
                ),
            ],
          ),
        const SizedBox(height: 6),
        // Ruudunlukijalle luvut ovat riveinä kuvan alla.
        Semantics(
          container: true,
          image: true,
          label: t('Lihaskartta edestä ja takaa. Samat luvut ovat riveinä kuvan alla.'),
          child: ExcludeSemantics(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: _sides == null
                    // Sama korkeus ennen kuvan latausta, ettei sivu hypähdä.
                    ? const AspectRatio(aspectRatio: 2 * 590 / 1137, child: SizedBox())
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          side(_sides!.$1, t('edestä')),
                          const SizedBox(width: 8),
                          side(_sides!.$2, t('takaa')),
                        ],
                      ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          picked == null
              ? t('Napauta lihasta, niin näet sen sarjat.')
              : done == null
              ? '${_name(picked)}: ${t('{0} sarjaa viikossa', [_num(widget.planned[picked] ?? 0)])}'
              : '${_name(picked)}: ${t('{0} / {1} sarjaa', [_num(done[picked] ?? 0), _num(widget.planned[picked] ?? 0)])}',
          style: picked == null ? small : const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 12,
          runSpacing: 2,
          children: [
            for (final (i, l)
                in (showPlan
                        ? [t('ei sarjoja'), t('alle 5 sarjaa'), '5–9', t('10 tai yli')]
                        : [t('ei vielä'), t('alle puolet'), t('yli puolet'), t('suunnitelma täynnä')])
                    .indexed)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: colors[i], borderRadius: BorderRadius.circular(3)),
                  ),
                  const SizedBox(width: 4),
                  Text(l, style: small),
                ],
              ),
          ],
        ),
        Text(t('Kuva: {0}, muokattu', ['Ryan Graves, CC BY 4.0']), style: small.copyWith(fontSize: 10)),
      ],
    );
  }
}

class _BodyPainter extends CustomPainter {
  final BodySide side;
  final Map<String, Color> colors;
  final Color body, line, pickedLine;
  final String? picked;
  _BodyPainter(this.side, this.colors, this.body, this.line, this.picked, this.pickedLine);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.height / side.size.height;
    canvas.scale(s);
    final fill = Paint()..color = body;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = .7 / s
      ..color = line;
    canvas.drawPath(side.base, fill);
    for (final (m, p) in side.shapes) {
      if (m.isNotEmpty) canvas.drawPath(p, fill..color = colors[m]!);
      canvas.drawPath(p, stroke);
    }
    stroke
      ..color = pickedLine
      ..strokeWidth = 1.5 / s;
    for (final (m, p) in side.shapes) {
      if (m.isNotEmpty && m == picked) canvas.drawPath(p, stroke);
    }
  }

  @override
  bool shouldRepaint(_BodyPainter o) =>
      o.side != side ||
      o.picked != picked ||
      o.body != body ||
      o.line != line ||
      o.colors.entries.any((e) => colors[e.key] != e.value);
}
