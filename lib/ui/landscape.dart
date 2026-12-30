import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import 'widgets.dart' show WordFit, bigText;

/// Tunturimaisema näkymän yläosassa (uusi ilme 30.12., luonnokset docs/facelift/maisema): päivällä taivas ja aurinko,
/// tummassa teemassa yö ja revontulet; logon kahvakuula lumella. Koriste, ei ruudunlukijalle.
class Landscape extends StatelessWidget {
  /// Kuula lumella; pois, kun otsikko tai painikkeet osuisivat siihen.
  final bool bell;

  /// Matala palkki: maisema kutistettuna alareunaan, jolloin otsikko on taivaan eikä tummien tuntureiden päällä.
  final bool low;

  /// Koko maisema tämän värin sävyssä (salitreenin iltarusko): vaaleudet ja tekstin kontrasti eivät muutu.
  final Color? tint;

  /// Vapaan taivaan korkeus yläreunasta: tähdet pysyvät sen sisällä, eivät otsikon tai painikkeen päällä.
  final double? clear;
  const Landscape({super.key, this.bell = true, this.low = false, this.tint, this.clear});

  /// Tekstin väri maiseman päällä.
  static Color ink(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? Colors.white : const Color(0xFF12305A);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: LandscapePainter(
          Theme.of(context).brightness == Brightness.dark,
          bell: bell,
          low: low,
          tint: tint,
          clear: clear,
        ),
        size: Size.infinite,
      ),
    ),
  );
}

class LandscapePainter extends CustomPainter {
  final bool night, bell, low;
  final Color? tint;
  final double? clear;
  const LandscapePainter(this.night, {this.bell = true, this.low = false, this.tint, this.clear});

  static const _stars = [(22, 20), (205, 8), (262, 30), (300, 2), (372, 24), (110, -8), (160, -22)];

  /// Tähtien paikat. Kun [clear] on annettu, kaikki ovat sen yläpuolella (30.12.: tähti osui otsikon B-kirjaimeen ja
  /// ?-painikkeeseen).
  List<Offset> stars(Size size) {
    final sx = size.width / _w, k = low ? .5 : 1.0;
    final top = clear;
    if (top != null && top < 10) return const [];
    return [
      for (final (a, b) in _stars)
        Offset(a * sx, top == null ? size.height - (172 - b) * k : 4 + (top - 8) * (b + 22) / 52),
    ];
  }

  /// Värin [c] vaaleus ja sävyn [tint] väri, sama kaava kuin BlendMode.color. Lasketaan tässä eikä ColorFilterillä,
  /// joka vaatisi oman piirtokerroksen (30.12.).
  static Color tinted(Color c, Color? tint) {
    if (tint == null) return c;
    double lum(double r, double g, double b) => .3 * r + .59 * g + .11 * b;
    final d = lum(c.r, c.g, c.b) - lum(tint.r, tint.g, tint.b);
    final v = [tint.r + d, tint.g + d, tint.b + d];
    final l = lum(v[0], v[1], v[2]);
    final lo = v.reduce(math.min), hi = v.reduce(math.max);
    double clip(double x) {
      if (lo < 0) x = l + (x - l) * l / (l - lo);
      if (hi > 1) x = l + (x - l) * (1 - l) / (hi - l);
      return x.clamp(0.0, 1.0);
    }

    return Color.from(alpha: c.a, red: clip(v[0]), green: clip(v[1]), blue: clip(v[2]));
  }

  /// Luonnoksen leveys; tunturit piirretään alareunasta ylöspäin, joten korkeampi otsikko (iso teksti) saa lisää taivasta.
  static const _w = 390.0;

  @override
  void paint(Canvas canvas, Size size) {
    Color ton(Color c) => tinted(c, tint);
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            for (final c
                in night ? const [Color(0xFF0B1D3F), Color(0xFF1F4E79)] : const [Color(0xFF8FCBEA), Color(0xFFFDEBC8)])
              ton(c),
          ],
        ).createShader(Offset.zero & size),
    );
    final sx = size.width / _w;
    // Leveällä näytöllä tunturit venyvät vain sivusuunnassa; kuula ja aurinko pysyvät pyöreinä.
    double x(double v) => v * sx;
    final k = low ? .5 : 1.0;
    double y(double v) => size.height - (172 - v) * k;

    if (night) {
      final star = Paint()..color = ton(Colors.white);
      for (final o in stars(size)) {
        canvas.drawCircle(o, 1.2, star);
      }
      final aurora = Path()
        ..moveTo(x(190), y(90))
        ..cubicTo(x(230), y(30), x(270), y(70), x(310), y(15))
        ..cubicTo(x(340), y(-20), x(370), y(-20), x(420), y(-30))
        ..lineTo(x(420), y(-70))
        ..cubicTo(x(350), y(-40), x(330), y(-30), x(290), y(5))
        ..cubicTo(x(255), y(35), x(220), y(30), x(190), y(90))
        ..close();
      canvas.drawPath(
        aurora,
        Paint()
          ..color = ton(const Color(0xBF4FDDA8))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    } else {
      canvas.drawCircle(Offset(x(272), y(8)), 20 * k, Paint()..color = ton(const Color(0xFFFFF6D8)));
    }

    void fell(Color c, double start, List<(double, double, double, double, double, double)> curves) {
      final p = Path()..moveTo(0, y(start));
      for (final (a, b, c, d, e, f) in curves) {
        p.cubicTo(x(a), y(b), x(c), y(d), x(e), y(f));
      }
      p
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(p, Paint()..color = ton(c));
    }

    fell(night ? const Color(0xFF2B4A78) : const Color(0xFFA9C6DC), 58, const [
      (50, 18, 90, 10, 140, 38),
      (190, 66, 230, -2, 290, 18),
      (340, 36, 365, 46, 390, 33),
    ]);
    fell(night ? const Color(0xFF1E3A63) : const Color(0xFF7FA8C6), 88, const [
      (70, 46, 130, 64, 190, 80),
      (250, 96, 310, 38, 390, 74),
    ]);
    fell(night ? const Color(0xFF142B4D) : const Color(0xFF557F9F), 114, const [
      (90, 86, 170, 106, 240, 108),
      (310, 109, 340, 88, 390, 104),
    ]);
    // Kuula lumirajan takana: lumi piirretään sen alaosan päälle.
    final body = Paint()..color = ton(night ? const Color(0xFFC9D3E2) : const Color(0xFF262B33));
    final o = Offset(x(low ? 350 : 292), y(125));
    if (bell) {
      final z = low ? .8 : 1.0;
      canvas.drawCircle(o - Offset(0, 14 * z), 17 * z, body);
      canvas.drawPath(
        Path()
          ..moveTo(o.dx - 8 * z, o.dy - 26 * z)
          ..lineTo(o.dx - 8 * z, o.dy - 31 * z)
          ..arcToPoint(Offset(o.dx + 8 * z, o.dy - 31 * z), radius: Radius.circular(8 * z))
          ..lineTo(o.dx + 8 * z, o.dy - 26 * z),
        Paint()
          ..color = body.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.5 * z,
      );
    }
    fell(night ? const Color(0xFF0D2039) : const Color(0xFFE9F1F5), 140, const [(100, 116, 210, 134, 390, 120)]);
  }

  @override
  bool shouldRepaint(covariant LandscapePainter old) =>
      old.night != night || old.bell != bell || old.low != low || old.tint != tint || old.clear != clear;
}

/// Maisema otsikon taustana ja sen alareunassa pyöristetty sivun reuna. Korkeus sisällön mukaan (iso teksti), vähintään
/// [minHeight]; vaakanäytöllä matalampi, jotta sisältö jää näkyviin. Tilapalkki maiseman päällä.
class LandscapeHeader extends StatelessWidget {
  final Widget child;
  final double minHeight;
  final bool bell;
  const LandscapeHeader({super.key, required this.child, this.minHeight = 172, this.bell = true});

  static const _sheet = 24.0;

  @override
  Widget build(BuildContext context) {
    final low = MediaQuery.sizeOf(context).height < 480;
    return Stack(
      children: [
        Positioned.fill(
          child: Landscape(bell: bell && !bigText(context), clear: MediaQuery.paddingOf(context).top + (low ? 6 : 14)),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: MediaQuery.paddingOf(context).top + (low ? 120 : minHeight)),
          child: Padding(
            padding: EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + (low ? 6 : 14), 14, _sheet + 14),
            child: child,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: -1, // ei hiusviivaa maiseman ja sivun väliin
          height: _sheet + 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(_sheet)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Tilapalkin kuvakkeet teeman mukaan (näkymässä ei ole AppBaria, joka asettaisi ne).
SystemUiOverlayStyle barStyle(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  // Vain tilapalkki: valmiit light/dark-tyylit värjäisivät myös alareunan navigointipalkin mustaksi.
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    systemStatusBarContrastEnforced: false,
  );
}

/// Näkymä, jonka otsikkomaisema vierii mukana: tilapalkin alle tulee sivun väri, kun maisema on vieritetty pois (muuten
/// teksti menisi kellon päälle).
class LandscapeScroll extends StatefulWidget {
  final Widget child;
  const LandscapeScroll({super.key, required this.child});

  @override
  State<LandscapeScroll> createState() => _LandscapeScrollState();
}

class _LandscapeScrollState extends State<LandscapeScroll> {
  bool _covered = false;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: barStyle(context),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
          final covered = n.metrics.pixels > 100;
          if (covered != _covered) setState(() => _covered = covered);
          return false;
        },
        child: Stack(
          children: [
            widget.child,
            if (_covered && top > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: top,
                child: ColoredBox(color: Theme.of(context).colorScheme.surface),
              ),
          ],
        ),
      ),
    );
  }
}

/// Kuvake värillisellä laatalla (rivit ja laatat uudessa ilmeessä).
class IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconTile(this.icon, this.color, {super.key, this.size = 42});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color.withValues(alpha: .15), borderRadius: BorderRadius.circular(size * .29)),
    child: Icon(icon, size: size * .55, color: color),
  );
}

/// Luettelon rivit yhdessä valkoisessa kortissa (asetukset, tietoa, ennätykset, ladatut kartat…).
class CardGroup extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry margin, padding;
  const CardGroup({
    super.key,
    required this.children,
    this.margin = EdgeInsets.zero,
    this.padding = const EdgeInsets.symmetric(vertical: 4),
  });

  @override
  Widget build(BuildContext context) => Card(
    margin: margin,
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: padding,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );
}

/// Kolmen pisteen valikon rivi: kuvake ja teksti; poisto punaisella.
PopupMenuItem<String> menuRow(BuildContext context, String value, IconData icon, String text, {bool danger = false}) {
  final tone = danger ? redText(context) : Theme.of(context).colorScheme.onSurfaceVariant;
  return PopupMenuItem(
    value: value,
    child: Row(
      children: [
        Icon(icon, size: 21, color: tone),
        const SizedBox(width: 14),
        Flexible(
          child: Text(text, style: danger ? TextStyle(color: tone) : null),
        ),
      ],
    ),
  );
}

/// Etusivun kortti yhtenä rivinä: kuvake, nimi ja tilanne lyhyesti; napautus avaa sisällön rivin alle (etusivu A,
/// käyttäjä 30.12.). Avattu pysyy auki, kunnes sovellus suljetaan.
class HomeRowCard extends StatefulWidget {
  final String id, title, summary;
  final IconData icon;
  final Color color;

  /// Poikkeama: ⚠ rivin lopussa, jottei se jää suljettuun korttiin piiloon.
  final Color? warn;
  final Widget child;
  const HomeRowCard({
    super.key,
    required this.id,
    required this.title,
    required this.summary,
    required this.icon,
    required this.color,
    required this.child,
    this.warn,
  });

  /// Avatut rivit.
  static final open = <String>{};

  @override
  State<HomeRowCard> createState() => _HomeRowCardState();
}

class _HomeRowCardState extends State<HomeRowCard> {
  bool get _open => HomeRowCard.open.contains(widget.id);

  void _toggle() => setState(() => _open ? HomeRowCard.open.remove(widget.id) : HomeRowCard.open.add(widget.id));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Semantics(
              button: true,
              expanded: _open,
              child: InkWell(
                key: ValueKey('homeRow_${widget.id}'),
                onTap: _toggle,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                  child: Row(
                    children: [
                      IconTile(widget.icon, widget.color),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            WordFit(widget.title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                            if (!_open && widget.summary.isNotEmpty)
                              Text(widget.summary, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      if (!_open && widget.warn != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Icon(Icons.warning_amber_rounded, size: 22, color: widget.warn),
                        ),
                      Icon(_open ? Icons.expand_less : Icons.expand_more, color: cs.onSurfaceVariant),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_open) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 14), child: widget.child),
        ],
      ),
    );
  }
}

/// Lyhyt saamen lipun väreissä oleva viiva otsikon alla.
class TitleStripe extends StatelessWidget {
  const TitleStripe({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox(width: 84, child: SamiBand(height: 5, pattern: false));
}

/// Yläpalkki uudessa ilmeessä: matala maisema, saamen viiva otsikon alla ja pyöristetty sivun reuna. [tint]: kirjauksen
/// sama maisema sen värissä (sarjat ja treenilista). [bell]: kuula lumella (välilehdet, lyhyt otsikko).
class LandscapeBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? title, leading;
  final List<Widget>? actions;

  /// Välilehtirivi sivun puolella, maiseman alla.
  final PreferredSizeWidget? bottom;
  final double toolbarHeight;
  final Color? tint;
  final bool bell, automaticallyImplyLeading;
  const LandscapeBar({
    super.key,
    this.title,
    this.leading,
    this.actions,
    this.bottom,
    this.toolbarHeight = kToolbarHeight,
    this.tint,
    this.bell = false,
    this.automaticallyImplyLeading = true,
  });

  static const _sheet = 16.0;

  /// Vaakanäytöllä ei viivaa: tila sisällölle.
  static bool get _low {
    final v = WidgetsBinding.instance.platformDispatcher.views.first;
    return v.physicalSize.height / v.devicePixelRatio < 480;
  }

  double get _extra => _sheet + (_low ? 0 : 12);

  @override
  Size get preferredSize => Size.fromHeight(toolbarHeight + _extra + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final surface = theme.colorScheme.surface;
    final ink = Landscape.ink(context);
    final tabs = bottom?.preferredSize.height ?? 0;
    final canPop = automaticallyImplyLeading && (leading != null || (ModalRoute.of(context)?.canPop ?? false));
    return IconButtonTheme(
      data: IconButtonThemeData(
        style: IconButton.styleFrom(
          backgroundColor: Colors.white.withValues(alpha: dark ? .14 : .8),
          foregroundColor: ink,
          disabledBackgroundColor: Colors.white.withValues(alpha: dark ? .06 : .4),
          fixedSize: const Size(40, 40),
          minimumSize: const Size(40, 40),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.padded,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      child: TextButtonTheme(
        data: TextButtonThemeData(
          style: TextButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: dark ? .14 : .8),
            foregroundColor: ink,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        child: AppBar(
          title: title,
          leading: leading,
          actions: actions == null ? null : [...actions!, const SizedBox(width: 8)],
          automaticallyImplyLeading: automaticallyImplyLeading,
          toolbarHeight: toolbarHeight,
          foregroundColor: ink,
          backgroundColor: surface,
          titleTextStyle: theme.textTheme.titleLarge?.copyWith(color: ink, fontSize: 21, fontWeight: FontWeight.w800),
          systemOverlayStyle: barStyle(context),
          flexibleSpace: Column(
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Kirjauksen väri (iltarusko): sävy vaihtuu, vaaleus ja tekstin kontrasti eivät.
                    Landscape(
                      low: true,
                      bell: tint == null && bell && !bigText(context),
                      clear: MediaQuery.paddingOf(context).top + 4,
                      tint: tint == null ? null : Color.lerp(tint, const Color(0xFFB9A8A6), dark ? .72 : .62),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: -1,
                      height: _sheet + 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(_sheet)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: tabs),
            ],
          ),
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(_extra + tabs),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: _extra,
                  child: _low
                      ? null
                      : Padding(
                          padding: EdgeInsets.only(left: canPop ? 72 : 16),
                          child: const Align(alignment: AlignmentDirectional.topStart, child: TitleStripe()),
                        ),
                ),
                ?bottom,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
