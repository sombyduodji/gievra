import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n.dart';
import '../theme.dart';

// Sivukuvan tikku-ukko liikeohjeisiin. Kaikki kulmat asteina, absoluuttisina segmentin suuntina:
// 0 = suoraan alas, 90 = eteenpäin (oikealle, katseen suuntaan), 180 = suoraan ylös, -90 = taaksepäin.
// Esim. seisova: vartalo 180, reisi 0, sääri 0, olkavarsi 0, kyynärvarsi 0.
//
// Etukuva (Motion.front): liikkeet, jotka tapahtuvat sivulle (vipunosto, loitonnus, ulkokierto). Samat kulmat, mutta
// 90 = kuvassa oikealle; oikea ja vasen raaja annetaan erikseen (arm / arm2), hartioilla ja lantiolla on leveys.
//
// Kiinnitetyt kädet ja jalat (Pose.hand, ankle): paikka kuvassa (lattia, tanko, penkki), johon ranne tai nilkka osuu
// koko liikkeen ajan. Kyynärpään ja polven kulmat lasketaan siitä; annettu fore-kulma kertoo, kummalle puolelle
// kyynärpää taipuu. Näin kädet ja jalat eivät liu'u eivätkä uppoa lattiaan.

enum Anchor { feet, hip, hands }

enum Implement { none, barbell, dumbbell, cable, machine, kettlebell, wheel }

/// Mihin väline piirretään: käsiin tai laitteen pehmusteeksi vartalon kohtaan.
enum LoadAt { hands, ankles, knees, shoulders }

class Pose {
  final double torso, thigh, shin, arm, fore;
  final double? thigh2, shin2, arm2, fore2; // toinen raaja (askelkyykky, kävely); oletus sama
  final double armLen; // olkavarren näkyvä pituus (1 = koko; alle 1, kun käsivarsi osoittaa sivulle kohti katsojaa)
  final Offset anchorAt; // kiinnityspiste (0..1 × 0..1), lattia y = 0.92
  final double foreLen, thighLen, torsoLen; // näkyvä pituus kuten armLen (kohti katsojaa osoittava osa näkyy lyhyenä)
  final double? foreLen2;
  final double? foot, foot2; // jalkaterän suunta; null = lattialla vaakaan, muuten kohtisuoraan sääreen nähden
  final double? head; // pään suunta hartioista; null = vartalon jatkeena
  final double? palm; // kämmenen suunta ranteesta (ranneliikkeet); null = ei piirretä
  final double shrug; // hartioiden nousu (olankohautus)
  final Offset? hand, hand2, ankle, ankle2; // kiinnitetyt ranteet ja nilkat
  const Pose({
    this.torso = 180,
    this.thigh = 0,
    this.shin = 0,
    this.arm = 0,
    this.fore = 0,
    this.thigh2,
    this.shin2,
    this.arm2,
    this.fore2,
    this.armLen = 1,
    this.anchorAt = const Offset(.5, .92),
    this.foreLen = 1,
    this.foreLen2,
    this.thighLen = 1,
    this.torsoLen = 1,
    this.foot,
    this.foot2,
    this.head,
    this.palm,
    this.shrug = 0,
    this.hand,
    this.hand2,
    this.ankle,
    this.ankle2,
  });

  /// Sama asento uusilla raajojen kulmilla.
  Pose _limbs({
    double? arm,
    double? fore,
    double? armLen,
    double? thigh,
    double? shin,
    double? arm2,
    double? fore2,
    double? thigh2,
    double? shin2,
    double? foot,
    double? foot2,
  }) => Pose(
    torso: torso,
    thigh: thigh ?? this.thigh,
    shin: shin ?? this.shin,
    arm: arm ?? this.arm,
    fore: fore ?? this.fore,
    thigh2: thigh2 ?? this.thigh2,
    shin2: shin2 ?? this.shin2,
    arm2: arm2 ?? this.arm2,
    fore2: fore2 ?? this.fore2,
    armLen: armLen ?? this.armLen,
    anchorAt: anchorAt,
    foreLen: foreLen,
    foreLen2: foreLen2,
    thighLen: thighLen,
    torsoLen: torsoLen,
    foot: foot ?? this.foot,
    foot2: foot2 ?? this.foot2,
    head: head,
    palm: palm,
    shrug: shrug,
    hand: hand,
    hand2: hand2,
    ankle: ankle,
    ankle2: ankle2,
  );

  /// Kulmat, joilla kiinnitetyt ranteet ja nilkat osuvat paikoilleen.
  Pose _pinned(Anchor a, bool front) {
    var p = this;
    if (ankle != null || ankle2 != null) {
      final j = solve(p, a, front: front);
      // Polvi taipuu eteen (sivukuva) tai ulospäin (etukuva).
      (double, double)? leg(Offset? to, Offset hip, double hint, bool out) => to == null
          ? null
          : _reach(
              to - hip,
              (th, sh) => _near(th - sh, 0) * (out ? 1 : -1) >= -1e-6 ? 0 : 1,
              _thigh * thighLen,
              _shin,
              hint,
            );
      final l1 = leg(ankle, j.hip1, thigh, true), l2 = leg(ankle2, j.hip2, thigh2 ?? thigh, !front);
      p = p._limbs(thigh: l1?.$1, shin: l1?.$2, thigh2: l2?.$1, shin2: l2?.$2);
    }
    if (hand != null || hand2 != null) {
      final j = solve(p, a, front: front);
      (double, double)? arm(Offset? to, Offset sh, double hintArm, double hintFore, double fl) => to == null
          ? null
          : _reach(
              to - sh,
              (_, f) => (_near(f, hintFore) - hintFore).abs(),
              _arm * armLen,
              _fore * fl,
              hintArm,
              hintFore,
            );
      final a1 = arm(hand, j.shoulder1, p.arm, p.fore, foreLen);
      final a2 = arm(hand2, j.shoulder2, p.arm2 ?? p.arm, p.fore2 ?? p.fore, foreLen2 ?? foreLen);
      p = p._limbs(arm: a1?.$1, fore: a1?.$2, arm2: a2?.$1, fore2: a2?.$2);
    }
    return p;
  }

  static double _l(double a, double b, double t) => a + (b - a) * t;
  static double? _ln(double? a, double? b, double fa, double fb, double t) =>
      a == null && b == null ? null : _l(a ?? fa, b ?? fb, t);

  Pose lerp(Pose o, double t) => Pose(
    torso: _l(torso, o.torso, t),
    thigh: _l(thigh, o.thigh, t),
    shin: _l(shin, o.shin, t),
    arm: _l(arm, o.arm, t),
    fore: _l(fore, o.fore, t),
    thigh2: _ln(thigh2, o.thigh2, thigh, o.thigh, t),
    shin2: _ln(shin2, o.shin2, shin, o.shin, t),
    arm2: _ln(arm2, o.arm2, arm, o.arm, t),
    fore2: _ln(fore2, o.fore2, fore, o.fore, t),
    armLen: _l(armLen, o.armLen, t),
    anchorAt: Offset.lerp(anchorAt, o.anchorAt, t)!,
    foreLen: _l(foreLen, o.foreLen, t),
    foreLen2: _ln(foreLen2, o.foreLen2, foreLen, o.foreLen, t),
    thighLen: _l(thighLen, o.thighLen, t),
    torsoLen: _l(torsoLen, o.torsoLen, t),
    foot: foot == null || o.foot == null ? null : _l(foot!, o.foot!, t),
    foot2: foot2 == null || o.foot2 == null ? null : _l(foot2!, o.foot2!, t),
    head: _ln(head, o.head, torso, o.torso, t),
    palm: palm == null || o.palm == null ? null : _l(palm!, o.palm!, t),
    shrug: _l(shrug, o.shrug, t),
    hand: hand == null || o.hand == null ? null : Offset.lerp(hand, o.hand, t),
    hand2: hand2 == null || o.hand2 == null ? null : Offset.lerp(hand2, o.hand2, t),
    ankle: ankle == null || o.ankle == null ? null : Offset.lerp(ankle, o.ankle, t),
    ankle2: ankle2 == null || o.ankle2 == null ? null : Offset.lerp(ankle2, o.ankle2, t),
  );
}

/// Kiinteä apuväline kuvassa (penkki, tanko, laatikko, taljan pylväs).
class Prop {
  final Rect? rect; // penkki, laatikko (0..1-koordinaatit)
  final double rotate; // penkin kallistus asteina (vinopenkki)
  final Offset? barFrom, barTo; // leuanvetotanko tms. viiva
  const Prop({this.rect, this.rotate = 0, this.barFrom, this.barTo});
}

class Motion {
  final Anchor anchor;
  final Pose start, end;
  final Implement implement;
  final Offset? cableFrom; // taljan väkipyörä
  final List<Prop> props;
  final bool bothArmsHold; // tanko molemmissa käsissä (piirretään yksi levy)
  final double seconds; // yksi toisto
  final double scale; // pienennys lattian keskipisteen ympäri, jotta pään yli -liikkeet mahtuvat

  /// Kädet (tanko) kulkevat suoraa linjaa alku- ja loppuasennon välillä, ja kyynärpää lasketaan siitä
  /// (punnerrukset: tanko ei kaarra sivulle, vaikka olkavarren kulma muuttuu paljon).
  final bool straightHands;

  final bool front; // etukuva (sivulle tapahtuvat liikkeet)
  final List<Pose> mids; // väliasennot alun ja lopun välissä (rinnalleveto ja punnerrus, burpee, ylösnousu)
  final LoadAt loadAt;
  final bool bothLoads; // kahvakuula myös toisessa kädessä
  final Offset? cableFrom2; // toinen väkipyörä (kaapeliristikkäis)
  final double? footPlate; // jalkaprässin alusta jalkojen mukana: alustan suunta asteina
  final bool hold; // pito (lankku, roikunta): alku ja loppu ovat lähes sama asento, paikallaan riittää yksi kuva
  const Motion({
    required this.anchor,
    required this.start,
    required this.end,
    this.implement = Implement.none,
    this.cableFrom,
    this.props = const [],
    this.bothArmsHold = true,
    this.seconds = 2.4,
    this.scale = .8,
    this.straightHands = false,
    this.front = false,
    this.mids = const [],
    this.loadAt = LoadAt.hands,
    this.bothLoads = false,
    this.cableFrom2,
    this.footPlate,
    this.hold = false,
  });

  /// Hetket, jotka näytetään vierekkäin, kun animaatiot on poistettu: alku, väliasennot ja loppu; pidosta vain alku.
  List<double> get stills => hold ? const [0] : [for (var i = 0; i <= mids.length + 1; i++) i / (mids.length + 1)];

  /// Seisaaltaan jalkaterät ovat lattiaa pitkin eivätkä käänny säären mukana.
  bool get _flatFeet => anchor == Anchor.feet && !front && [start, ...mids, end].every((p) => p.shin.abs() <= 65);

  /// Asento hetkellä t (0 = alku, 1 = loppu).
  Pose at(double t) {
    final p = _at(t);
    if (!_flatFeet || p.foot != null) return p;
    // Irti lattiasta oleva toinen jalka jää kohtisuoraan sääreensä nähden.
    return p._limbs(foot: 90, foot2: p.shin2 == null || p.shin2 == p.shin ? 90 : null);
  }

  Pose _at(double t) {
    final keys = [start, ...mids, end];
    final x = t.clamp(0.0, 1.0) * (keys.length - 1);
    final i = x.floor().clamp(0, keys.length - 2);
    final p = keys[i]._pinned(anchor, front).lerp(keys[i + 1]._pinned(anchor, front), x - i)._pinned(anchor, front);
    if (!straightHands) return p;
    // Ranteen paikka olkapäästä: suora viiva alku- ja loppuasennon välillä.
    Offset wrist(Pose q) => _dir(q.arm) * _arm * q.armLen + _dir(q.fore) * _fore;
    final w0 = wrist(start), w1 = wrist(end);
    final target = w0 + (w1 - w0) * t;
    // Kyynärvarsi pysyy alku- ja loppuasennon suunnassa (punnerruksissa lähes pystyssä, kyynärpää tangon alla).
    // Olkavarsi osoittaa liikkeen keskellä sivulle, joten sivukuvassa se näkyy lyhyempänä.
    final elbow = target - _dir(p.fore) * _fore;
    final len = elbow.distance;
    double arm, fore = p.fore, armLen;
    if (len <= _arm) {
      arm = len < 1e-3 ? p.arm : _deg(elbow);
      armLen = (len / _arm).clamp(.05, 1.0);
    } else {
      final hint = p.fore;
      (arm, fore) = _reach(target, (_, f) => (_near(f, hint) - hint).abs(), _arm, _fore, p.arm, hint);
      armLen = 1;
    }
    return p._limbs(arm: arm, fore: fore, armLen: armLen);
  }
}

double _deg(Offset v) => math.atan2(v.dx, v.dy) * 180 / math.pi;

/// Sama suunta kuin [a], mutta enintään puoli kierrosta suunnasta [to]: kulmien väli ei kierrä turhaan ympäri.
double _near(double a, double to) => to + (a - to + 540) % 360 - 180;

/// Kahden nivelen käänteiskinematiikka: raajan yläosan ([l1]) ja alaosan ([l2]) kulmat, joilla raajan pää on
/// pisteessä [v] (olkapäästä tai lonkasta). Kahdesta ratkaisusta valitaan se, jonka [cost] on pienempi.
(double, double) _reach(
  Offset v,
  double Function(double upper, double lower) cost,
  double l1,
  double l2,
  double hint1, [
  double? hint2,
]) {
  final phi = _deg(v);
  final d = v.distance.clamp((l1 - l2).abs() + 1e-4, l1 + l2 - 1e-4);
  final cosA = ((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)).clamp(-1.0, 1.0);
  final alpha = math.acos(cosA) * 180 / math.pi;
  final to = _dir(phi) * d;
  (double, double) sol(double upper) {
    final u = _near(upper, hint1);
    return (u, _near(_deg(to - _dir(u) * l1), hint2 ?? u));
  }

  final s1 = sol(phi + alpha), s2 = sol(phi - alpha);
  return cost(s1.$1, s1.$2) <= cost(s2.$1, s2.$2) ? s1 : s2;
}

// Segmenttien pituudet (kuvan korkeus = 1).
const _torso = .30, _thigh = .24, _shin = .24, _arm = .16, _fore = .15, _head = .055, _neck = .03;

Offset _dir(double deg) {
  final r = deg * math.pi / 180;
  return Offset(math.sin(r), math.cos(r));
}

/// Hartioiden ja lantion puolileveys etukuvassa.
const _shoulderHalf = .055, _hipHalf = .03;

class Joints {
  final Offset hip, shoulder, head, knee, ankle, knee2, ankle2, elbow, wrist, elbow2, wrist2;
  final Offset shoulder1, shoulder2, hip1, hip2; // raajojen tyvet (sivukuvassa samat kuin shoulder ja hip)
  Joints(
    this.hip,
    this.shoulder,
    this.head,
    this.knee,
    this.ankle,
    this.knee2,
    this.ankle2,
    this.elbow,
    this.wrist,
    this.elbow2,
    this.wrist2,
    this.shoulder1,
    this.shoulder2,
    this.hip1,
    this.hip2,
  );
}

Joints solve(Pose p, Anchor a, {bool front = false}) {
  // Lasketaan lantiosta ja siirretään niin, että kiinnityspiste osuu paikalleen.
  const hip0 = Offset.zero;
  final up = _dir(p.torso);
  final side = Offset(-up.dy, up.dx); // etukuvassa oikea hartia (vartalo pystyssä: +x)
  final sh = hip0 + up * _torso * p.torsoLen;
  final head = sh + _dir(p.head ?? p.torso) * (_neck + _head) * (front ? p.torsoLen : 1);
  final top = sh + up * p.shrug;
  final sh1 = front ? top + side * _shoulderHalf : top, sh2 = front ? top - side * _shoulderHalf : top;
  final h1 = front ? hip0 + const Offset(_hipHalf, 0) : hip0, h2 = front ? hip0 - const Offset(_hipHalf, 0) : hip0;
  final kn = h1 + _dir(p.thigh) * _thigh * p.thighLen;
  final an = kn + _dir(p.shin) * _shin;
  final kn2 = h2 + _dir(p.thigh2 ?? p.thigh) * _thigh * p.thighLen;
  final an2 = kn2 + _dir(p.shin2 ?? p.shin) * _shin;
  final el = sh1 + _dir(p.arm) * _arm * p.armLen;
  final wr = el + _dir(p.fore) * _fore * p.foreLen;
  final el2 = sh2 + _dir(p.arm2 ?? p.arm) * _arm * p.armLen;
  final wr2 = el2 + _dir(p.fore2 ?? p.fore) * _fore * (p.foreLen2 ?? p.foreLen);
  final ref = switch (a) {
    Anchor.feet => an,
    Anchor.hip => hip0,
    Anchor.hands => wr,
  };
  final d = p.anchorAt - ref;
  return Joints(
    hip0 + d,
    sh + d,
    head + d,
    kn + d,
    an + d,
    kn2 + d,
    an2 + d,
    el + d,
    wr + d,
    el2 + d,
    wr2 + d,
    sh1 + d,
    sh2 + d,
    h1 + d,
    h2 + d,
  );
}

class FigurePainter extends CustomPainter {
  final Motion m;
  final double t; // 0..1..0 (edestakaisin)
  final Color body, faint, floor;
  FigurePainter(this.m, this.t, {required this.body, required this.faint, required this.floor});

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final ox = (size.width - s) / 2;
    final k = m.scale;
    // Skaalaus lattian keskipisteen (0.5, 0.925) ympäri: lattia pysyy paikallaan.
    Offset P(Offset o) => Offset(ox + (.5 + (o.dx - .5) * k) * s, (.925 + (o.dy - .925) * k) * s);
    final pose = m.at(t);
    final j = solve(pose, m.anchor, front: m.front);

    // Lattia
    canvas.drawLine(
      P(const Offset(.05, .925)),
      P(const Offset(.95, .925)),
      Paint()
        ..color = floor
        ..strokeWidth = 2,
    );
    // Apuvälineet
    final propPaint = Paint()..color = faint.withValues(alpha: .5);
    for (final pr in m.props) {
      if (pr.rect != null) {
        final r = Rect.fromPoints(P(pr.rect!.topLeft), P(pr.rect!.bottomRight));
        canvas.save();
        canvas.translate(r.center.dx, r.center.dy);
        canvas.rotate(pr.rotate * math.pi / 180);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: r.width, height: r.height),
            const Radius.circular(4),
          ),
          propPaint,
        );
        canvas.restore();
      }
      if (pr.barFrom != null) {
        canvas.drawLine(
          P(pr.barFrom!),
          P(pr.barTo!),
          Paint()
            ..color = faint
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    // Taljat
    for (final (from, to) in [(m.cableFrom, j.wrist), (m.cableFrom2, j.wrist2)]) {
      if (from == null) continue;
      canvas.drawCircle(P(from), s * .018 * k, Paint()..color = faint);
      canvas.drawLine(
        P(from),
        P(to),
        Paint()
          ..color = faint
          ..strokeWidth = 1.5,
      );
    }
    // Jalkaprässin alusta kulkee jalkojen mukana.
    if (m.footPlate != null) {
      final along = _dir(m.footPlate!) * .1, c = j.ankle + _dir(m.footPlate! + 90) * .025;
      canvas.drawLine(
        P(c - along),
        P(c + along),
        Paint()
          ..color = faint
          ..strokeWidth = s * .03 * k
          ..strokeCap = StrokeCap.round,
      );
    }

    final w = s * .028 * k;
    Paint line(Color c, [double k = 1]) => Paint()
      ..color = c
      ..strokeWidth = w * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    void limb(List<Offset> pts, Paint paint) {
      final path = Path()..moveTo(P(pts.first).dx, P(pts.first).dy);
      for (final o in pts.skip(1)) {
        path.lineTo(P(o).dx, P(o).dy);
      }
      canvas.drawPath(path, paint);
    }

    // Kaukaiset raajat himmeämpinä; etukuvassa molemmat puolet ovat yhtä lähellä.
    final near = line(body), far = m.front ? near : line(faint);
    // Jalkaterät: annettuun suuntaan (seistessä lattiaa pitkin), muuten kohtisuoraan sääreen nähden varpaiden puolelle
    // (reiden ojennuksessa ja selinmakuulla ylös, punnerrusasennossa lattiaa kohti). Etukuvassa lyhyinä ulospäin.
    Offset toe(Offset kn, Offset a, double? dir, double side) {
      if (m.front) return a + Offset(.022 * side, .004);
      if (dir != null) return a + _dir(dir) * .055;
      final d = a - kn;
      final len = d.distance == 0 ? 1.0 : d.distance;
      return a + Offset(d.dy, -d.dx) / len * .055;
    }

    limb([
      j.hip2,
      j.knee2,
      j.ankle2,
      toe(j.knee2, j.ankle2, pose.foot2 ?? (pose.shin2 == null ? pose.foot : null), -1),
    ], far);
    limb([j.shoulder2, j.elbow2, j.wrist2], far);
    canvas.drawLine(P(j.hip), P(j.shoulder), line(body, 1.25));
    if (m.front) {
      limb([j.shoulder1, j.shoulder, j.shoulder2], near);
      limb([j.hip1, j.hip2], near);
    }
    limb([j.hip1, j.knee, j.ankle, toe(j.knee, j.ankle, pose.foot, 1)], near);
    canvas.drawCircle(P(j.head), s * _head * k, Paint()..color = body);
    final palmEnd = pose.palm == null ? null : j.wrist + _dir(pose.palm!) * .05;
    limb([j.shoulder1, j.elbow, j.wrist, ?palmEnd], near);

    // Laitteen pehmuste nilkoissa, polvissa tai hartioilla
    if (m.loadAt != LoadAt.hands) {
      final pads = switch (m.loadAt) {
        LoadAt.ankles => [j.ankle, j.ankle2],
        LoadAt.knees => [j.knee, j.knee2],
        _ => [j.shoulder1, j.shoulder2],
      };
      for (final o in pads) {
        canvas.drawCircle(P(o), s * .032 * k, Paint()..color = Sami.blue);
        canvas.drawCircle(P(o), s * .012 * k, Paint()..color = Sami.yellow);
      }
      return;
    }
    // Väline käsissä
    final hand = palmEnd ?? j.wrist;
    switch (m.implement) {
      case Implement.barbell when m.front:
        // Tanko edestä: levyt päissä.
        final c = (j.wrist + j.wrist2) / 2;
        canvas.drawLine(P(c - const Offset(.27, 0)), P(c + const Offset(.27, 0)), line(faint, .5));
        for (final x in [-.22, .22]) {
          final r = Rect.fromCenter(center: P(c + Offset(x, 0)), width: s * .035 * k, height: s * .15 * k);
          canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(s * .01 * k)), Paint()..color = Sami.red);
        }
      case Implement.barbell:
        canvas.drawCircle(P(hand), s * .075 * k, Paint()..color = Sami.red);
        canvas.drawCircle(P(hand), s * .05 * k, Paint()..color = Sami.blue);
        canvas.drawCircle(P(hand), s * .015 * k, Paint()..color = Sami.yellow);
      case Implement.dumbbell:
        // Yhden käden liikkeissä (toinen käsi annettu erikseen) toisessa kädessä ei ole painoa.
        if (m.front || (pose.arm2 == null && palmEnd == null)) {
          canvas.drawCircle(
            P(j.wrist2),
            s * .032 * k,
            Paint()..color = m.front ? Sami.red : Sami.red.withValues(alpha: .5),
          );
        }
        canvas.drawCircle(P(hand), s * .032 * k, Paint()..color = Sami.red);
      case Implement.cable:
        canvas.drawCircle(P(hand), s * .016 * k, Paint()..color = Sami.yellow);
        if (m.cableFrom2 != null) canvas.drawCircle(P(j.wrist2), s * .016 * k, Paint()..color = Sami.yellow);
      case Implement.kettlebell:
        // Edestä kahdella kädellä pidetty kuula on käsien välissä.
        final shared = m.front && (j.wrist - j.wrist2).distance < .13;
        final main = shared ? ((j.wrist + j.wrist2) / 2, (j.wrist + j.wrist2) / 2) : (j.wrist, j.elbow);
        for (final (wr, el) in [if (m.bothLoads) (j.wrist2, j.elbow2), main]) {
          // Kahva kädessä, kuula roikkuu kyynärvarren jatkeena; etukuvassa suoraan alas.
          final dirv = wr - el;
          final u = m.front || dirv.distance == 0 ? const Offset(0, 1) : dirv / dirv.distance;
          // Kyynärvarsi ylöspäin (etuasento, pään yli): kuula lepää ranteen takana kyynärvartta vasten.
          final c = dirv.dy < -.075 ? wr + const Offset(-.034, .012) : wr + u * .045;
          canvas.drawCircle(
            P(wr),
            s * .016 * k,
            Paint()
              ..color = Sami.red
              ..style = PaintingStyle.stroke
              ..strokeWidth = s * .008 * k,
          );
          canvas.drawCircle(P(c), s * .034 * k, Paint()..color = Sami.red);
        }
      case Implement.wheel:
        canvas.drawCircle(P(hand), s * .045 * k, Paint()..color = Sami.red);
        canvas.drawCircle(P(hand), s * .015 * k, Paint()..color = Sami.yellow);
      case Implement.machine:
        canvas.drawCircle(P(hand), s * .02 * k, Paint()..color = Sami.blue);
        if (m.front) canvas.drawCircle(P(j.wrist2), s * .02 * k, Paint()..color = Sami.blue);
      case Implement.none:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant FigurePainter old) => old.t != t || old.m != m || old.body != body;
}

/// Toistuva animaatio: alku -> loppu -> alku, pehmeä kiihdytys. Kun puhelimen "Poista animaatiot" on päällä, alku,
/// väliasennot ja loppu näkyvät vierekkäin paikallaan ([Motion.stills]), yli kolme kuvaa kahdella rivillä.
class FigureAnimation extends StatefulWidget {
  final Motion motion;
  final double size;
  const FigureAnimation({super.key, required this.motion, this.size = 220});
  @override
  State<FigureAnimation> createState() => _FigureAnimationState();
}

class _FigureAnimationState extends State<FigureAnimation> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (widget.motion.seconds * 1000).round()),
  );
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget figure(double t) => CustomPaint(
      painter: FigurePainter(
        widget.motion,
        t,
        body: cs.onSurface,
        faint: cs.onSurfaceVariant,
        floor: cs.outlineVariant,
      ),
    );
    final Widget child;
    if (_still) {
      final ts = widget.motion.stills;
      final perRow = ts.length <= 3 ? ts.length : (ts.length / 2).ceil();
      child = LayoutBuilder(
        builder: (_, box) {
          final side = math.min(widget.size, box.maxWidth / perRow); // kaikki kuvat samankokoisia
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < ts.length; i += perRow)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final t in ts.skip(i).take(perRow)) SizedBox.square(dimension: side, child: figure(t)),
                  ],
                ),
            ],
          );
        },
      );
    } else {
      child = SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(animation: _c, builder: (_, _) => figure(Curves.easeInOut.transform(_c.value))),
      );
    }
    return Semantics(container: true, image: true, label: t('Kuva liikkeestä'), child: child);
  }
}
