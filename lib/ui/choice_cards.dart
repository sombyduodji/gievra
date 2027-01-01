import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import 'landscape.dart';
import 'widgets.dart' show LangFlag, WordFitText, WordFit;

// Kuvalliset valinnat ja aloituspainikkeet (käyttäjä 30.12.: teema, tekstin koko, liikkeiden nimet ym. samaan tyyliin).

/// Yksi vaihtoehto: kuva ja nimi. Kuva on koriste, ruudunlukija lukee nimen.
class Choice<T> {
  final T value;
  final String label;
  final Widget art;
  const Choice(this.value, this.label, this.art);
}

/// Vaihtoehdot vierekkäisinä kortteina, valittu keltaisella kehyksellä (sama ilme kuin kielivalinnassa).
class ChoiceCards<T> extends StatelessWidget {
  final T value;
  final List<Choice<T>> choices;
  final ValueChanged<T> onChanged;
  final double artHeight;
  const ChoiceCards({
    super.key,
    required this.value,
    required this.choices,
    required this.onChanged,
    this.artHeight = 40,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final room = (box.maxWidth - 8 * (choices.length - 1)) / choices.length - 14;
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, c) in choices.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _ChoiceTile(
                  label: c.label,
                  art: c.art,
                  selected: c.value == value,
                  exclusive: true,
                  room: room,
                  artHeight: artHeight,
                  onTap: () {
                    if (c.value != value) onChanged(c.value);
                  },
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}

/// Yksi kuvallinen valinta ruudukossa ([PickGrid]).
class Pick {
  final Key? key;
  final String label;
  final Widget art;
  final bool selected;
  final VoidCallback onTap;
  const Pick({this.key, required this.label, required this.art, required this.selected, required this.onTap});
}

/// Monta vaihtoehtoa kuvina usealla rivillä (levyt ja tangot). [exclusive]: vain yksi kerrallaan.
class PickGrid extends StatelessWidget {
  final List<Pick> picks;
  final int columns;
  final bool exclusive;
  final double artHeight;
  const PickGrid({super.key, required this.picks, this.columns = 4, this.exclusive = true, this.artHeight = 40});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final room = (box.maxWidth - 8 * (columns - 1)) / columns - 14;
      return Column(
        children: [
          for (var i = 0; i < picks.length; i += columns)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = i; j < i + columns; j++) ...[
                      if (j > i) const SizedBox(width: 8),
                      Expanded(
                        child: j >= picks.length
                            ? const SizedBox()
                            : _ChoiceTile(
                                key: picks[j].key,
                                label: picks[j].label,
                                art: picks[j].art,
                                selected: picks[j].selected,
                                exclusive: exclusive,
                                room: room,
                                artHeight: artHeight,
                                onTap: picks[j].onTap,
                              ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Valintakortti: kuva ja nimi, valittu keltaisella kehyksellä.
class _ChoiceTile extends StatelessWidget {
  final String label;
  final Widget art;
  final bool selected, exclusive;

  /// Nimen leveys kortissa. Monisanainen nimi rivittyy, liian pitkä sana pienenee.
  final double room;
  final double artHeight;
  final VoidCallback onTap;
  const _ChoiceTile({
    super.key,
    required this.label,
    required this.art,
    required this.selected,
    required this.exclusive,
    required this.room,
    required this.artHeight,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: exclusive ? true : null,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: selected ? Sami.yellow.withValues(alpha: .16) : cs.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? Sami.yellow : cs.outlineVariant, width: selected ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 9),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  height: artHeight,
                  child: Center(
                    child: FittedBox(fit: BoxFit.scaleDown, child: art),
                  ),
                ),
                const SizedBox(height: 7),
                WordFitText(
                  label,
                  width: room,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, height: 1.2, fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Paneelin otsikko: kuvakelaatta, nimi ja pieni lisärivi.
class SheetHead extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? sub;
  const SheetHead(this.icon, this.color, this.title, {super.key, this.sub});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      children: [
        IconTile(icon, color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: LayoutBuilder(
                  builder: (context, box) => WordFitText(
                    title,
                    width: box.maxWidth,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              if (sub != null)
                Text(sub!, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Asetuksen otsikko: pieni kuvakelaatta ja nimi.
class SettingHead extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  final EdgeInsetsGeometry padding;
  const SettingHead(
    this.icon,
    this.color,
    this.text, {
    super.key,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 8),
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Semantics(
      header: true,
      child: Row(
        children: [
          IconTile(icon, color, size: 30),
          const SizedBox(width: 10),
          Expanded(
            child: WordFit(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    ),
  );
}

/// Teema: pieni Gievran näkymä päivällä, yöllä tai puoliksi (Auto seuraa puhelinta).
class ThemeArt extends StatelessWidget {
  final ThemeMode mode;
  const ThemeArt(this.mode, {super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 78,
    height: 62,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _MiniScreen(mode == ThemeMode.dark)),
          if (mode == ThemeMode.system)
            ClipPath(
              clipper: const _Diagonal(),
              child: CustomPaint(painter: const _MiniScreen(true)),
            ),
        ],
      ),
    ),
  );
}

class _Diagonal extends CustomClipper<Path> {
  const _Diagonal();
  @override
  Path getClip(Size s) => Path()
    ..moveTo(s.width * .66, 0)
    ..lineTo(s.width, 0)
    ..lineTo(s.width, s.height)
    ..lineTo(s.width * .34, s.height)
    ..close();
  @override
  bool shouldReclip(_Diagonal old) => false;
}

class _MiniScreen extends CustomPainter {
  final bool night;
  const _MiniScreen(this.night);

  @override
  void paint(Canvas c, Size s) {
    // Maisema omassa koossaan ja pienennettynä: samat tunturit, aurinko ja revontulet kuin otsikoissa.
    const natural = Size(300, 205);
    c.save();
    c.scale(s.width / natural.width);
    LandscapePainter(night, bell: false).paint(c, natural);
    c.restore();
    final top = s.width / natural.width * natural.height - 16;
    RRect box(double l, double t, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r));
    c.drawRRect(
      box(0, top, s.width, s.height, 6),
      Paint()..color = night ? const Color(0xFF0B1220) : const Color(0xFFF4F6FB),
    );
    final y = top + 6;
    c.drawRRect(box(7, y, (s.width - 18) / 2, 9, 3), Paint()..color = Sami.red);
    c.drawRRect(box(11 + (s.width - 18) / 2, y, (s.width - 18) / 2, 9, 3), Paint()..color = Sami.green);
    c.drawRRect(box(7, y + 13, s.width - 14, 20, 3), Paint()..color = night ? const Color(0xFF22304A) : Colors.white);
  }

  @override
  bool shouldRepaint(_MiniScreen old) => old.night != night;
}

/// Tekstin koko: "Aa" kunkin koon omassa suhteessa; ei puhelimen tekstikoon mukaan, muuten isot olisivat samankokoisia.
class TextSizeArt extends StatelessWidget {
  final String size;
  const TextSizeArt(this.size, {super.key});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      for (final (s, c) in [('A', redText(context)), ('a', blueText(context))])
        Text(
          s,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: 24 * Settings.textSizes[size]!,
            fontWeight: FontWeight.w800,
            height: 1.1,
            color: c,
          ),
        ),
    ],
  );
}

/// Kieli lippuna; Molemmat: kaksi lippua limittäin.
class FlagArt extends StatelessWidget {
  final List<String> codes;
  const FlagArt(this.codes, {super.key});

  @override
  Widget build(BuildContext context) => codes.length == 1
      ? LangFlag(codes.single, height: 24)
      : SizedBox(
          width: 60,
          height: 38,
          child: Stack(
            children: [
              Positioned(left: 0, top: 0, child: LangFlag(codes[0], height: 22)),
              Positioned(right: 0, bottom: 0, child: LangFlag(codes[1], height: 22)),
            ],
          ),
        );
}

/// Kuvakelaatta tai kaksi vierekkäin (Molemmat).
class IconArt extends StatelessWidget {
  final List<(IconData, Color)> icons;
  const IconArt(this.icons, {super.key});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, (icon, color)) in icons.indexed) ...[
        if (i > 0) const SizedBox(width: 4),
        IconTile(icon, color, size: 38),
      ],
    ],
  );
}

/// Levypaino: koko ja väri painon mukaan.
class PlateArt extends StatelessWidget {
  final double size;
  final Color color;
  const PlateArt(this.size, this.color, {super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _Plate(color));
}

class _Plate extends CustomPainter {
  final Color color;
  const _Plate(this.color);

  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), r = s.width / 2;
    c.drawCircle(o, r, Paint()..color = color);
    c.drawCircle(
      o,
      r * .74,
      Paint()
        ..color = Colors.white.withValues(alpha: .45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .09,
    );
    c.drawCircle(o, r * .36, Paint()..color = const Color(0xFFD9DEE8));
    c.drawCircle(o, r * .17, Paint()..color = const Color(0xFF3A4252));
  }

  @override
  bool shouldRepaint(_Plate old) => old.color != color;
}

/// Levyn väri painon mukaan (kilpailulevyjen värit; 50 kg tumma, pienet harmaina).
Color plateColor(double kg) => switch (kg) {
  >= 50 => const Color(0xFF4A5468),
  >= 25 => Sami.red,
  >= 20 => Sami.blue,
  >= 15 => const Color(0xFFE0A800),
  >= 10 => const Color(0xFF00843D),
  _ => const Color(0xFF8792A6),
};

/// Levyn koko omien levyjen ruudukossa.
double plateArtSize(double kg) => switch (kg) {
  >= 20 => 40,
  >= 15 => 38,
  >= 10 => 35,
  >= 5 => 30,
  >= 2 => 26,
  >= 1 => 22,
  _ => 18,
};

/// Tanko ilman levyjä: suora tai kuusikulma (hex bar), pituus painon mukaan.
class BarArt extends StatelessWidget {
  final double width;
  final bool hex;
  const BarArt({super.key, this.width = 56, this.hex = false});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(width, hex ? 26 : 14), painter: _Bar(Theme.of(context).colorScheme.onSurfaceVariant, hex));
}

class _Bar extends CustomPainter {
  final Color color;
  final bool hex;
  const _Bar(this.color, this.hex);

  @override
  void paint(Canvas c, Size s) {
    final y = s.height / 2, w = s.width;
    final thin = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 3;
    final sleeve = Paint()..color = color;
    void box(double l, double width, double h) =>
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(l, y - h / 2, width, h), const Radius.circular(2)), sleeve);
    final end = w * .2;
    box(0, end, 6);
    box(w - end, end, 6);
    box(end, 3, 13);
    box(w - end - 3, 3, 13);
    if (!hex) return c.drawLine(Offset(end, y), Offset(w - end, y), thin);
    final l = end + 3, r = w - end - 3, d = (r - l) * .25;
    c.drawPath(
      Path()
        ..moveTo(l, y)
        ..lineTo(l + d, 2)
        ..lineTo(r - d, 2)
        ..lineTo(r, y)
        ..lineTo(r - d, s.height - 2)
        ..lineTo(l + d, s.height - 2)
        ..close(),
      thin,
    );
  }

  @override
  bool shouldRepaint(_Bar old) => old.color != color || old.hex != hex;
}

/// Kevennysviikko: nousevat viikot ja viimeinen matala.
class WeeksArt extends StatelessWidget {
  final int weeks;
  const WeeksArt(this.weeks, {super.key});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      for (var i = 0; i < weeks; i++)
        Container(
          width: 5,
          height: i == weeks - 1 ? 11 : 15 + 17 * i / math.max(1, weeks - 2),
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            color: i == weeks - 1 ? greenText(context) : redText(context).withValues(alpha: .8),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
    ],
  );
}

/// Sali tai Liikunta: värillinen tunturimaisema, kuvake valkoisella laatalla ja nuoli (etusivu ja päivän sivu,
/// käyttäjä 30.12.). Maisema on tekstin alla tummempi, joten valkoinen teksti erottuu.
class StartTile extends StatelessWidget {
  final bool gym;
  final String title, semantics;
  final String? sub;
  final IconData? icon;

  /// Kuvakkeen tilalla lajin emoji.
  final String? emoji;
  final VoidCallback onTap;
  const StartTile({
    super.key,
    required this.gym,
    required this.title,
    required this.semantics,
    required this.onTap,
    this.sub,
    this.icon,
    this.emoji,
  });

  @override
  Widget build(BuildContext context) {
    final color = gym ? Sami.red : const Color(0xFF00843D);
    return Semantics(
      button: true,
      label: semantics,
      // excludeSemantics pudottaa lapsen napautustoiminnon: ilman omaa onTapia TalkBack ei voinut painaa.
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: CustomPaint(
          painter: _StartFells(gym),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                        child: emoji == null
                            ? Icon(icon, size: 27, color: color)
                            : Text(emoji!, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 24)),
                      ),
                      const Spacer(),
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .2), shape: BoxShape.circle),
                        child: const Icon(Icons.chevron_right_rounded, size: 22, color: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Vakiokorkeus: Sali ja Liikunta samalla tasolla, vaikka pitkä sana pienenee (käyttäjä 15.11.).
                      SizedBox(
                        height: MediaQuery.textScalerOf(context).scale(20) * 1.2,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            title,
                            maxLines: 1,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      if (sub != null) Text(sub!, style: const TextStyle(color: Colors.white, fontSize: 13)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StartFells extends CustomPainter {
  final bool gym;
  const _StartFells(this.gym);

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    // Vaaleampi taivas ylhäällä, aurinko tunturin takana.
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: gym ? const [Color(0xFFE2503F), Sami.red] : const [Color(0xFF1E9E58), Color(0xFF00843D)],
        ).createShader(Offset.zero & s),
    );
    c.drawCircle(Offset(w * .53, h * .37), h * .15, Paint()..color = const Color(0xFFFFE9B8).withValues(alpha: .55));
    void fell(double start, List<double> v, Color color) => c.drawPath(
      Path()
        ..moveTo(0, h * start)
        ..cubicTo(w * v[0], h * v[1], w * v[2], h * v[3], w * v[4], h * v[5])
        ..cubicTo(w * v[6], h * v[7], w * v[8], h * v[9], w, h * v[10])
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = color,
    );
    final far = gym ? const Color(0xFFC4291B) : const Color(0xFF0B7F41);
    final near = gym ? const Color(0xFFA81C10) : const Color(0xFF00652F);
    fell(.5, const [.16, .3, .3, .34, .46, .47, .62, .6, .78, .22, .4], far);
    fell(.66, const [.2, .5, .42, .56, .6, .64, .76, .7, .88, .56, .6], near);
  }

  @override
  bool shouldRepaint(_StartFells old) => old.gym != gym;
}

/// Tyhjä luettelo: pieni maisema, kuvake ja teksti kortissa.
class EmptyCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const EmptyCard(this.icon, this.color, this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SizedBox(
            height: 108,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const Landscape(low: true, bell: false),
                Center(
                  child: Container(
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: IconTile(icon, color, size: 52),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

/// Asetusrivin nimi: rivittyy sanojen välistä, ja liian pitkä sana pienenee eikä katkea keskeltä (saame, suuri teksti).
class RowTitle extends StatelessWidget {
  final String text;
  const RowTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => WordFitText(text, width: box.maxWidth, style: const TextStyle()),
  );
}
