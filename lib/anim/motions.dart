import 'package:flutter/material.dart';

import 'figure.dart';

// Liikkeiden sivukuva-animaatiot. Kulmat: 0 alas, 90 eteen, 180 ylös, -90 taakse (ks. figure.dart).
// Liikeperheet jakavat saman perusliikkeen; muunnelmat muuttavat vain eroavat kohdat.

const _floor = .92;
const _benchTop = Prop(rect: Rect.fromLTRB(.18, .63, .78, .68));
const _benchLegs = Prop(rect: Rect.fromLTRB(.24, .68, .28, .92));
const _benchLegs2 = Prop(rect: Rect.fromLTRB(.68, .68, .72, .92));
const _seat = Prop(rect: Rect.fromLTRB(.34, .7, .58, .75));
const _seatPost = Prop(rect: Rect.fromLTRB(.44, .75, .48, .92));
const _seatBack = Prop(rect: Rect.fromLTRB(.36, .36, .4, .7));
// Reiden laitteissa istutaan korkeammalla, jotta sääret mahtuvat liikkumaan.
const _highSeat = Prop(rect: Rect.fromLTRB(.34, .6, .58, .65));
const _highSeatPost = Prop(rect: Rect.fromLTRB(.44, .65, .48, .92));
const _highSeatBack = Prop(rect: Rect.fromLTRB(.335, .28, .375, .62));
// Vinopenkki: selkänoja 35° ja istuin.
const _inclineBench = [
  Prop(rect: Rect.fromLTRB(.227, .501, .627, .551), rotate: 35),
  Prop(rect: Rect.fromLTRB(.58, .63, .78, .68)),
  Prop(rect: Rect.fromLTRB(.36, .52, .4, .92)),
  _benchLegs2,
];
// Matala tanko ja sen pylväs (vaakasoutu, kehonpainoliikkeet) päältä katsottuna päästä.
Prop _post(double x, double y) => Prop(barFrom: Offset(x, y), barTo: Offset(x, _floor));

// --- Kyykyt --------------------------------------------------------------
// Alku: seisoen. Ala: reisi vaakatasossa, polvet eteen (sääri -30), vartalo kallistuu.
Motion _squat({
  double lean = 40,
  double armS = -35,
  double foreS = 165,
  Implement imp = Implement.barbell,
  List<Prop> props = const [],
}) => Motion(
  anchor: Anchor.feet,
  implement: imp,
  props: props,
  start: Pose(torso: 180, arm: armS, fore: foreS, anchorAt: const Offset(.5, _floor)),
  end: Pose(
    torso: 180 - lean,
    thigh: 85,
    shin: -32,
    arm: armS - lean * .3,
    fore: foreS - lean,
    anchorAt: const Offset(.5, _floor),
  ),
);

final _backSquat = _squat();
final _lowBar = _squat(lean: 48, armS: -50);
final _frontSquat = _squat(lean: 22, armS: 100, foreS: -95);
final _goblet = _squat(lean: 20, armS: 30, foreS: 175, imp: Implement.dumbbell);
// Boksikyykky: lantio taakse laatikolle, sääret lähes pystyssä.
final _boxSquat = Motion(
  anchor: Anchor.feet,
  implement: Implement.barbell,
  props: const [Prop(rect: Rect.fromLTRB(.2, .7, .42, .92))],
  start: const Pose(torso: 180, arm: -35, fore: 165, anchorAt: Offset(.55, _floor)),
  end: const Pose(torso: 132, thigh: 86, shin: -10, arm: -50, fore: 117, anchorAt: Offset(.55, _floor)),
);

// Hack-kyykky: selkä kelkan tyynyä vasten, kelkka liukuu viistoa kiskoa, jalat alustalla edessä.
final _hackSquat = Motion(
  anchor: Anchor.hip,
  loadAt: LoadAt.shoulders,
  props: const [
    Prop(rect: Rect.fromLTRB(.369, .13, .409, .87), rotate: -30),
    Prop(rect: Rect.fromLTRB(.56, .86, .8, .9), rotate: -30),
  ],
  start: const Pose(
    torso: 210,
    thigh: 30,
    shin: 30,
    arm: 40,
    fore: 212,
    foot: 120,
    ankle: Offset(.66, .85),
    anchorAt: Offset(.424, .44),
  ),
  end: const Pose(
    torso: 210,
    thigh: 90,
    shin: -20,
    arm: 40,
    fore: 212,
    foot: 120,
    ankle: Offset(.66, .85),
    anchorAt: Offset(.544, .65),
  ),
);

// --- Maastavedot ja lonkkasarana -----------------------------------------
/// Maastaveto: tanko lattiasta suoraan ylös lähellä sääriä. [bar] = tangon paikka alussa.
Motion _deadlift({
  double thigh = 72,
  double shin = -15,
  double torso = 108,
  Offset bar = const Offset(.56, .843),
  Implement imp = Implement.barbell,
}) => Motion(
  anchor: Anchor.feet,
  implement: imp,
  seconds: 2.8,
  start: Pose(torso: torso, thigh: thigh, shin: shin, hand: bar, anchorAt: const Offset(.5, _floor)),
  end: const Pose(torso: 180, hand: Offset(.515, .449), anchorAt: Offset(.5, _floor)),
);

/// Sumoasento edestä: jalat leveällä, polvet ulos, kädet jalkojen välissä.
Motion _sumoStance({Implement imp = Implement.kettlebell, bool pull = false}) => Motion(
  anchor: Anchor.hip,
  front: true,
  implement: imp,
  seconds: pull ? 1.8 : 2.8,
  start: Pose(
    torsoLen: .5,
    thigh: 60,
    shin: 0,
    thigh2: -60,
    shin2: 0,
    arm2: 0,
    ankle: const Offset(.7, _floor),
    ankle2: const Offset(.3, _floor),
    hand: Offset(imp == Implement.barbell ? .54 : .515, .845),
    hand2: Offset(imp == Implement.barbell ? .46 : .485, .845),
    anchorAt: const Offset(.5, .69),
  ),
  end: Pose(
    thigh: 20,
    shin: 20,
    thigh2: -20,
    shin2: -20,
    arm: pull ? 105 : 0,
    fore: pull ? -80 : 0,
    armLen: pull ? .8 : 1,
    arm2: pull ? -105 : 0,
    fore2: pull ? 80 : 0,
    ankle: const Offset(.7, _floor),
    ankle2: const Offset(.3, _floor),
    hand: pull ? null : Offset(imp == Implement.barbell ? .54 : .52, .505),
    hand2: pull ? null : Offset(imp == Implement.barbell ? .46 : .48, .505),
    anchorAt: const Offset(.5, .5),
  ),
);

final _conventional = _deadlift();
final _sumo = _sumoStance(imp: Implement.barbell);
final _kbSumo = _sumoStance();
final _rackPull = _deadlift(thigh: 32, shin: -8, torso: 118, bar: const Offset(.585, .635));
final _rdl = Motion(
  anchor: Anchor.feet,
  implement: Implement.barbell,
  seconds: 2.8,
  start: const Pose(torso: 180, thigh: 5, shin: -5, hand: Offset(.52, .452), anchorAt: Offset(.5, _floor)),
  end: const Pose(torso: 100, thigh: 30, shin: -8, hand: Offset(.56, .69), anchorAt: Offset(.5, _floor)),
);
// Suorin jaloin: tanko käy lattiassa.
final _stiffLeg = Motion(
  anchor: Anchor.feet,
  implement: Implement.barbell,
  seconds: 2.8,
  start: const Pose(torso: 180, hand: Offset(.515, .449), anchorAt: Offset(.5, _floor)),
  end: const Pose(torso: 69, thigh: 20, shin: -2, hand: Offset(.565, .84), anchorAt: Offset(.5, _floor)),
);
final _goodMorning = Motion(
  anchor: Anchor.feet,
  implement: Implement.barbell,
  seconds: 2.8,
  start: const Pose(torso: 180, thigh: 5, shin: -5, arm: -35, fore: 165, anchorAt: Offset(.5, _floor)),
  end: const Pose(torso: 100, thigh: 25, shin: -10, arm: -115, fore: 85, anchorAt: Offset(.5, _floor)),
);

// --- Penkki ja työnnöt -----------------------------------------------------
Motion _benchPress({
  double torso = -90,
  Implement imp = Implement.barbell,
  double elbow = 38,
  double armLen = .85,
  bool floor = false,
}) {
  final incline = torso != -90;
  final hip = floor ? const Offset(.6, .885) : const Offset(.62, .6);
  final feet = Offset(floor ? .82 : .85, floor ? .915 : _floor);
  Pose pose(double arm, double len) => Pose(
    torso: torso,
    head: torso - (floor ? 18 : 8),
    thigh: 75,
    ankle: feet,
    foot: 90,
    arm: arm,
    fore: 180,
    armLen: len,
    anchorAt: hip,
  );
  return Motion(
    anchor: Anchor.hip,
    implement: imp,
    straightHands: true,
    props: floor
        ? const []
        : incline
        ? _inclineBench
        : const [_benchTop, _benchLegs, _benchLegs2],
    start: pose(180, 1),
    end: pose(elbow, armLen),
  );
}

final _bench = _benchPress();
final _closeGrip = _benchPress(elbow: 45, armLen: .95);
final _floorPress = _benchPress(floor: true, elbow: 76, armLen: .6);
final _dbBench = _benchPress(imp: Implement.dumbbell, elbow: 27);
final _incline = _benchPress(torso: -125, elbow: 24, armLen: 1);
final _dbIncline = _benchPress(torso: -125, elbow: 20, armLen: 1, imp: Implement.dumbbell);
// Rintaprässi laitteessa: istuen, kahvat rinnan korkeudelta suoraan eteen.
final _machineChestPress = Motion(
  anchor: Anchor.hip,
  implement: Implement.machine,
  props: const [_seat, _seatPost, _seatBack],
  start: const Pose(torso: 180, thigh: 90, arm: -45, fore: 85, hand: Offset(.53, .47), anchorAt: Offset(.45, .68)),
  end: const Pose(torso: 180, thigh: 90, arm: 75, fore: 85, hand: Offset(.75, .45), anchorAt: Offset(.45, .68)),
);

Motion _ohp({Implement imp = Implement.barbell, bool seated = false}) {
  final at = seated ? const Offset(.45, .68) : const Offset(.5, _floor);
  return Motion(
    anchor: seated ? Anchor.hip : Anchor.feet,
    implement: imp,
    straightHands: true,
    scale: seated ? .8 : .72,
    props: seated ? const [_seat, _seatPost, _seatBack] : const [],
    start: Pose(thigh: seated ? 90 : 0, arm: 35, fore: 170, anchorAt: at),
    end: Pose(thigh: seated ? 90 : 0, arm: 178, fore: 180, anchorAt: at),
  );
}

final _press = _ohp();
final _dbPress = _ohp(imp: Implement.dumbbell, seated: true);
final _machinePress = _ohp(imp: Implement.machine, seated: true);
final _pushPress = Motion(
  anchor: Anchor.feet,
  implement: Implement.barbell,
  straightHands: true,
  seconds: 1.8,
  scale: .72,
  start: const Pose(torso: 180, thigh: 20, shin: -18, arm: 35, fore: 170, anchorAt: Offset(.5, _floor)),
  end: const Pose(torso: 180, arm: 178, fore: 180, anchorAt: Offset(.5, _floor)),
);

final _dips = Motion(
  anchor: Anchor.hands,
  props: const [Prop(barFrom: Offset(.42, .4), barTo: Offset(.68, .4))],
  start: const Pose(torso: 175, thigh: 10, shin: -60, arm: 5, fore: 0, anchorAt: Offset(.55, .4)),
  end: const Pose(torso: 160, thigh: 20, shin: -60, arm: -80, fore: 10, anchorAt: Offset(.55, .4)),
);
final _benchDips = Motion(
  anchor: Anchor.hands,
  props: const [
    Prop(rect: Rect.fromLTRB(.12, .6, .4, .65)),
    Prop(rect: Rect.fromLTRB(.2, .65, .24, .92)),
  ],
  start: const Pose(
    torso: 180,
    thigh: 52,
    arm: -15,
    fore: -8,
    ankle: Offset(.79, .905),
    foot: 145,
    anchorAt: Offset(.36, .6),
  ),
  end: const Pose(
    torso: 175,
    thigh: 70,
    arm: -65,
    fore: 8,
    ankle: Offset(.79, .905),
    foot: 145,
    anchorAt: Offset(.36, .6),
  ),
);

/// Vartalo suorana linjana nilkoista hartioihin: [up] ja [down] = linjan nousu asteina ylhäällä ja alhaalla.
/// Kädet ja jalat pysyvät paikoillaan.
Motion _bodyLine({
  required double up,
  required double down,
  required Offset hand,
  Offset ankle = const Offset(.06, .868),
  List<Prop> props = const [],
  double fore = 20,
  double foreEnd = 12,
  double arm = -10,
  double armEnd = -60,
  double armLenEnd = 1,
  double? foot,
  double seconds = 2.4,
}) => Motion(
  anchor: Anchor.feet,
  props: props,
  seconds: seconds,
  start: Pose(
    torso: 90 + up,
    thigh: up - 90,
    shin: up - 90,
    arm: arm,
    fore: fore,
    hand: hand,
    foot: foot,
    anchorAt: ankle,
  ),
  end: Pose(
    torso: 90 + down,
    thigh: down - 90,
    shin: down - 90,
    arm: armEnd,
    fore: foreEnd,
    armLen: armLenEnd,
    hand: hand,
    foot: foot,
    anchorAt: ankle,
  ),
);
final _pushUp = _bodyLine(up: 19.5, down: 5, hand: const Offset(.8, .915), armLenEnd: .75);

// --- Vedot ---------------------------------------------------------------
// Kulmasoutu: vartalo ~45° kumarassa, tanko vatsaan, kyynärpäät taakse.
Motion _bentRow({Implement imp = Implement.barbell, double torso = 115}) => Motion(
  anchor: Anchor.feet,
  implement: imp,
  start: Pose(torso: torso, thigh: 25, shin: -15, arm: 0, fore: 0, anchorAt: const Offset(.5, _floor)),
  end: Pose(torso: torso, thigh: 25, shin: -15, arm: -60, fore: 5, anchorAt: const Offset(.5, _floor)),
);

final _barbellRow = _bentRow();
// Pendlay: joka toisto lähtee lattiasta, vartalo lähes vaakatasossa.
final _pendlay = Motion(
  anchor: Anchor.feet,
  implement: Implement.barbell,
  start: const Pose(torso: 97, thigh: 58, shin: -20, hand: Offset(.63, .84), anchorAt: Offset(.5, _floor)),
  end: const Pose(
    torso: 97,
    thigh: 58,
    shin: -20,
    arm: -70,
    fore: 10,
    hand: Offset(.6, .62),
    anchorAt: Offset(.5, _floor),
  ),
);
// Yhden käden soutu: toinen käsi ja polvi penkillä.
Motion _benchRow(Implement imp) => Motion(
  anchor: Anchor.feet,
  implement: imp,
  props: const [
    Prop(rect: Rect.fromLTRB(.14, .7, .9, .75)),
    Prop(rect: Rect.fromLTRB(.2, .75, .24, .92)),
    Prop(rect: Rect.fromLTRB(.8, .75, .84, .92)),
  ],
  start: const Pose(
    torso: 97,
    thigh: 8,
    shin: -6,
    foot: 90,
    thigh2: 0,
    shin2: -90,
    foot2: -90,
    arm2: 0,
    fore2: 10,
    hand2: Offset(.74, .69),
    anchorAt: Offset(.43, _floor),
  ),
  end: const Pose(
    torso: 97,
    thigh: 8,
    shin: -6,
    foot: 90,
    thigh2: 0,
    shin2: -90,
    foot2: -90,
    arm: -70,
    fore: 0,
    arm2: 0,
    fore2: 10,
    hand2: Offset(.74, .69),
    anchorAt: Offset(.43, _floor),
  ),
);
final _dbRow = _benchRow(Implement.dumbbell);
final _chestSupportedRow = Motion(
  anchor: Anchor.feet,
  implement: Implement.dumbbell,
  // Penkki rintakehän alla vartalon suuntaisesti (lantio ~(.42, .47), olkapää ~(.65, .28)); yksi jalka keskellä.
  props: const [
    Prop(rect: Rect.fromLTRB(.41, .41, .77, .46), rotate: -40),
    Prop(rect: Rect.fromLTRB(.57, .45, .605, .92)),
  ],
  start: const Pose(torso: 130, thigh: -8, shin: -28, anchorAt: Offset(.275, _floor)),
  end: const Pose(torso: 130, thigh: -8, shin: -28, arm: -60, fore: 5, anchorAt: Offset(.275, _floor)),
);
final _seatedRow = Motion(
  anchor: Anchor.hip,
  implement: Implement.cable,
  cableFrom: const Offset(.95, .6),
  props: const [
    Prop(rect: Rect.fromLTRB(.25, .74, .55, .79)),
    Prop(rect: Rect.fromLTRB(.83, .74, .86, .92)),
  ],
  start: const Pose(
    torso: 168,
    thigh: 100,
    ankle: Offset(.8, .87),
    arm: 75,
    fore: 75,
    hand: Offset(.74, .53),
    anchorAt: Offset(.38, .73),
  ),
  end: const Pose(
    torso: 182,
    thigh: 100,
    ankle: Offset(.8, .87),
    arm: -40,
    fore: 85,
    hand: Offset(.44, .59),
    anchorAt: Offset(.38, .73),
  ),
);
// Soutulaite: rinta tyynyä vasten, kahvat vaakasuoraan kylkiin.
final _machineRow = Motion(
  anchor: Anchor.hip,
  implement: Implement.machine,
  props: const [
    _seat,
    _seatPost,
    Prop(rect: Rect.fromLTRB(.49, .4, .53, .6)),
    Prop(rect: Rect.fromLTRB(.5, .6, .52, .92)),
  ],
  start: const Pose(thigh: 90, arm: 70, fore: 75, hand: Offset(.74, .47), anchorAt: Offset(.45, .68)),
  end: const Pose(thigh: 90, arm: -50, fore: 85, hand: Offset(.47, .5), anchorAt: Offset(.45, .68)),
);
const _pullUpBar = [Prop(barFrom: Offset(.3, -.08), barTo: Offset(.7, -.08))];
const _onBar = Offset(.52, -.08);
const _hang = Pose(thigh: 10, shin: -75, arm: 178, fore: 180, anchorAt: _onBar);
const _chinOver = Pose(torso: 172, thigh: 20, shin: -70, arm: 22, fore: 168, anchorAt: _onBar);
final _pullUp = Motion(anchor: Anchor.hands, seconds: 2.6, scale: .68, props: _pullUpBar, start: _hang, end: _chinOver);
final _latPulldown = Motion(
  anchor: Anchor.hip,
  implement: Implement.cable,
  cableFrom: const Offset(.55, -.06),
  props: const [
    _seat,
    _seatPost,
    Prop(rect: Rect.fromLTRB(.55, .6, .63, .64)),
  ],
  start: const Pose(torso: 172, thigh: 90, arm: 170, fore: 176, anchorAt: Offset(.45, .68)),
  end: const Pose(torso: 166, thigh: 90, arm: 15, fore: 165, anchorAt: Offset(.45, .68)),
);
final _straightArm = Motion(
  anchor: Anchor.feet,
  implement: Implement.cable,
  cableFrom: const Offset(.88, -.04),
  start: const Pose(torso: 160, thigh: 15, shin: -10, arm: 128, fore: 134, anchorAt: Offset(.4, _floor)),
  end: const Pose(torso: 160, thigh: 15, shin: -10, arm: 5, fore: 12, anchorAt: Offset(.4, _floor)),
);
// Selän ojennus 45° penkissä: tyyny reisien yläosassa, kädet rinnalla ristissä.
final _hyperext = Motion(
  anchor: Anchor.hip,
  props: const [
    Prop(rect: Rect.fromLTRB(.33, .56, .51, .61), rotate: -40),
    Prop(rect: Rect.fromLTRB(.42, .6, .46, .92)),
    Prop(rect: Rect.fromLTRB(.1, .85, .24, .89)),
  ],
  start: const Pose(torso: 130, thigh: -50, shin: -50, arm: -20, fore: 118, anchorAt: Offset(.5, .5)),
  end: const Pose(torso: 48, thigh: -50, shin: -50, arm: -102, fore: 36, anchorAt: Offset(.5, .5)),
);

// --- Kädet ---------------------------------------------------------------
Motion _curl({Implement imp = Implement.barbell, double armFwd = 0}) => Motion(
  anchor: Anchor.feet,
  implement: imp,
  seconds: 2.2,
  start: Pose(torso: 180, arm: armFwd, fore: armFwd, anchorAt: const Offset(.5, _floor)),
  end: Pose(torso: 180, arm: armFwd + 5, fore: 155, anchorAt: const Offset(.5, _floor)),
);

final _bbCurl = _curl();
final _dbCurl = _curl(imp: Implement.dumbbell);
final _cableCurl = Motion(
  anchor: Anchor.feet,
  implement: Implement.cable,
  cableFrom: const Offset(.78, .9),
  start: const Pose(torso: 180, arm: 5, fore: 10, anchorAt: Offset(.45, _floor)),
  end: const Pose(torso: 180, arm: 10, fore: 155, anchorAt: Offset(.45, _floor)),
);
final _preacher = Motion(
  anchor: Anchor.hip,
  implement: Implement.barbell,
  props: const [
    _seat,
    _seatPost,
    Prop(rect: Rect.fromLTRB(.425, .47, .635, .52), rotate: 45),
    Prop(rect: Rect.fromLTRB(.58, .57, .61, .92)),
  ],
  start: const Pose(torso: 165, thigh: 90, arm: 45, fore: 58, anchorAt: Offset(.45, .68)),
  end: const Pose(torso: 165, thigh: 90, arm: 45, fore: 172, anchorAt: Offset(.45, .68)),
);
final _pushdown = Motion(
  anchor: Anchor.feet,
  implement: Implement.cable,
  cableFrom: const Offset(.66, .04),
  start: const Pose(torso: 172, thigh: 8, shin: -8, arm: 8, fore: 120, anchorAt: Offset(.45, _floor)),
  end: const Pose(torso: 172, thigh: 8, shin: -8, arm: 5, fore: 5, anchorAt: Offset(.45, _floor)),
);
final _skullcrusher = Motion(
  anchor: Anchor.hip,
  implement: Implement.barbell,
  props: const [_benchTop, _benchLegs, _benchLegs2],
  // Olkavarsi hieman pään puolelle; kyynärpää koukistuu niin, että tanko laskee otsalle (pään suuntaan). Ennen
  // kyynärvarsi kääntyi jalkojen puolelle eli kyynärpää taipui väärin päin (käyttäjä 16.11.). 195 → 315 kiertää
  // pään kautta (270 = taakse).
  start: const Pose(torso: -90, thigh: 75, shin: 5, arm: 195, fore: 195, anchorAt: Offset(.62, .6)),
  end: const Pose(torso: -90, thigh: 75, shin: 5, arm: 195, fore: 315, anchorAt: Offset(.62, .6)),
);
final _overheadExt = Motion(
  anchor: Anchor.feet,
  implement: Implement.dumbbell,
  // Paino laskee pään taakse (ei eteen): 178 → 335 kiertää taakse (270).
  start: const Pose(torso: 180, arm: 180, fore: 178, anchorAt: Offset(.5, _floor)),
  end: const Pose(torso: 180, arm: 180, fore: 335, anchorAt: Offset(.5, _floor)),
);

// --- Jalat ---------------------------------------------------------------
// Jalkaprässi 45°: selkä penkkiä vasten, alusta liikkuu jalkojen mukana; polvet eivät lukitu.
final _legPress = Motion(
  anchor: Anchor.hip,
  footPlate: 45,
  props: const [
    Prop(rect: Rect.fromLTRB(.05, .621, .41, .671), rotate: 35),
    Prop(rect: Rect.fromLTRB(.36, .755, .54, .8)),
    Prop(rect: Rect.fromLTRB(.42, .8, .46, .92)),
  ],
  start: const Pose(
    torso: -125,
    thigh: 170,
    shin: 95,
    arm: 60,
    fore: 50,
    foot: 225,
    ankle: Offset(.62, .54),
    anchorAt: Offset(.42, .72),
  ),
  end: const Pose(
    torso: -125,
    thigh: 140,
    shin: 130,
    arm: 60,
    fore: 50,
    foot: 225,
    ankle: Offset(.75, .39),
    anchorAt: Offset(.42, .72),
  ),
);
final _legExt = Motion(
  anchor: Anchor.hip,
  loadAt: LoadAt.ankles,
  props: const [_highSeat, _highSeatPost, _highSeatBack],
  start: const Pose(torso: 176, thigh: 90, shin: 0, arm: 5, fore: 0, anchorAt: Offset(.45, .58)),
  end: const Pose(torso: 176, thigh: 90, shin: 87, arm: 5, fore: 0, anchorAt: Offset(.45, .58)),
);
// Reiden koukistus maaten: vatsallaan penkillä, kantapäät kohti pakaroita.
final _legCurl = Motion(
  anchor: Anchor.hip,
  loadAt: LoadAt.ankles,
  props: const [
    Prop(rect: Rect.fromLTRB(.29, .61, .92, .66)),
    Prop(rect: Rect.fromLTRB(.38, .66, .42, .92)),
    Prop(rect: Rect.fromLTRB(.78, .66, .82, .92)),
  ],
  start: const Pose(torso: 92, thigh: -90, shin: -92, arm: 60, fore: 0, anchorAt: Offset(.5, .58)),
  end: const Pose(torso: 92, thigh: -90, shin: -205, arm: 60, fore: 0, anchorAt: Offset(.5, .58)),
);
// Istuen: reisituki reisien päällä, kantapäät penkin alle.
final _seatedLegCurl = Motion(
  anchor: Anchor.hip,
  loadAt: LoadAt.ankles,
  props: const [
    _highSeat,
    _highSeatPost,
    _highSeatBack,
    Prop(rect: Rect.fromLTRB(.56, .5, .66, .54)),
  ],
  start: const Pose(torso: 176, thigh: 90, shin: 80, arm: 5, fore: 0, anchorAt: Offset(.45, .58)),
  end: const Pose(torso: 176, thigh: 90, shin: -22, arm: 5, fore: 0, anchorAt: Offset(.45, .58)),
);
// Pohjenousu: päkiä pysyy korokkeella, kantapää laskee sen alapuolelle ja nousee ylös.
const _heelLow = Offset(.49, .888), _heelHigh = Offset(.508, .815);
const _calfBlock = Prop(rect: Rect.fromLTRB(.52, .875, .68, .92));
final _calfStanding = Motion(
  anchor: Anchor.feet,
  loadAt: LoadAt.shoulders,
  seconds: 1.8,
  scale: .75,
  props: const [_calfBlock],
  start: const Pose(arm: 40, fore: 160, foot: 113, anchorAt: _heelLow),
  end: const Pose(arm: 40, fore: 160, foot: 32, anchorAt: _heelHigh),
);
final _calfSingle = Motion(
  anchor: Anchor.feet,
  seconds: 1.8,
  scale: .75,
  props: [_calfBlock, _post(.64, .3)],
  start: const Pose(thigh2: 15, shin2: -70, foot: 113, arm: 10, fore: 60, hand: Offset(.64, .31), anchorAt: _heelLow),
  end: const Pose(thigh2: 15, shin2: -70, foot: 32, arm: 10, fore: 60, hand: Offset(.64, .31), anchorAt: _heelHigh),
);
final _calfSeated = Motion(
  anchor: Anchor.hip,
  loadAt: LoadAt.knees,
  seconds: 1.8,
  props: const [
    _seat,
    _seatPost,
    Prop(rect: Rect.fromLTRB(.69, .875, .85, .92)),
  ],
  start: const Pose(
    torso: 176,
    thigh: 92,
    arm: 30,
    fore: 75,
    foot: 113,
    ankle: Offset(.66, .888),
    anchorAt: Offset(.45, .67),
  ),
  end: const Pose(
    torso: 176,
    thigh: 105,
    arm: 30,
    fore: 75,
    foot: 32,
    ankle: Offset(.678, .815),
    anchorAt: Offset(.45, .67),
  ),
);
// Hip thrust: lavat penkin reunalla, tanko lantiolla, lantio ylös vaakatasoon.
final _hipThrust = Motion(
  anchor: Anchor.hip,
  implement: Implement.barbell,
  props: const [
    Prop(rect: Rect.fromLTRB(.04, .7, .25, .76)),
    Prop(rect: Rect.fromLTRB(.11, .76, .15, .92)),
  ],
  start: const Pose(
    torso: -121,
    head: -135,
    thigh: 130,
    ankle: Offset(.71, _floor),
    foot: 90,
    arm: 70,
    fore: 60,
    hand: Offset(.47, .79),
    anchorAt: Offset(.457, .835),
  ),
  end: const Pose(
    torso: -90,
    head: -120,
    thigh: 92,
    ankle: Offset(.71, _floor),
    foot: 90,
    arm: 70,
    fore: 85,
    hand: Offset(.48, .64),
    anchorAt: Offset(.5, .68),
  ),
);
Motion _lunge({Implement imp = Implement.dumbbell, bool rearOnBench = false}) {
  final front = Offset(rearOnBench ? .64 : .68, _floor);
  final rear = rearOnBench ? const Offset(.17, .655) : const Offset(.19, .87);
  final rearFoot = rearOnBench ? -75.0 : 25.0;
  Pose pose(Offset hip, double torso) =>
      Pose(torso: torso, thigh: 45, ankle: front, foot: 90, thigh2: -20, ankle2: rear, foot2: rearFoot, anchorAt: hip);
  return Motion(
    anchor: Anchor.hip,
    implement: imp,
    props: rearOnBench
        ? const [Prop(rect: Rect.fromLTRB(.04, .68, .24, .73)), Prop(rect: Rect.fromLTRB(.12, .73, .16, .92))]
        : const [],
    start: pose(Offset(rearOnBench ? .47 : .44, rearOnBench ? .48 : .51), 180),
    end: pose(Offset(rearOnBench ? .4 : .43, rearOnBench ? .66 : .67), 172),
  );
}

final _lungeDb = _lunge();
final _bulgarian = _lunge(rearOnBench: true);
final _walk = Motion(
  anchor: Anchor.hip,
  implement: Implement.dumbbell,
  seconds: 0.9,
  start: const Pose(torso: 180, thigh: 22, shin: -5, thigh2: -18, shin2: -30, anchorAt: Offset(.5, .44)),
  end: const Pose(torso: 180, thigh: -18, shin: -30, thigh2: 22, shin2: -5, anchorAt: Offset(.5, .44)),
);

// --- Keskivartalo ----------------------------------------------------------
final _plank = Motion(
  hold: true,
  anchor: Anchor.feet,
  seconds: 3,
  start: const Pose(torso: 99, thigh: -81, shin: -81, arm: 0, fore: 90, anchorAt: Offset(.06, .868)),
  end: const Pose(torso: 99.6, thigh: -80.4, shin: -80.4, arm: 0, fore: 90, anchorAt: Offset(.06, .868)),
);
// Vatsarutistus: vain lapaluut nousevat, kädet pään vieressä.
final _crunch = Motion(
  anchor: Anchor.hip,
  start: const Pose(
    torso: -90,
    head: -108,
    thigh: 130,
    ankle: Offset(.76, .915),
    foot: 90,
    arm: 170,
    fore: -60,
    hand: Offset(.13, .845),
    anchorAt: Offset(.5, .89),
  ),
  end: const Pose(
    torso: -113,
    head: -138,
    thigh: 130,
    ankle: Offset(.76, .915),
    foot: 90,
    arm: 150,
    fore: -80,
    hand: Offset(.18, .69),
    anchorAt: Offset(.5, .89),
  ),
);
final _hangingRaise = Motion(
  anchor: Anchor.hands,
  scale: .62,
  props: const [Prop(barFrom: Offset(.3, -.26), barTo: Offset(.7, -.26))],
  start: const Pose(thigh: 5, shin: 0, arm: 178, fore: 180, anchorAt: Offset(.5, -.26)),
  end: const Pose(torso: 172, thigh: 97, shin: 88, arm: 178, fore: 180, anchorAt: Offset(.5, -.26)),
);

// --- Kahvakuula -------------------------------------------------------------
// Heilautus: lonkkasarana, kuula jalkojen välistä rinnan korkeudelle; kädet ovat vain koukut.
const _kbBottom = Pose(torso: 118, thigh: 28, shin: -12, arm: -25, fore: -30, anchorAt: Offset(.5, _floor));
const _kbRack = Pose(torso: 180, arm: 15, fore: 165, anchorAt: Offset(.5, _floor));
const _kbOverhead = Pose(torso: 180, arm: 178, fore: 180, anchorAt: Offset(.5, _floor));
final _kbSwing = Motion(
  anchor: Anchor.feet,
  implement: Implement.kettlebell,
  seconds: 1.1,
  start: _kbBottom,
  end: const Pose(torso: 180, arm: 90, fore: 90, anchorAt: Offset(.5, _floor)),
);
final _kbDeadlift = _deadlift(imp: Implement.kettlebell, bar: const Offset(.55, .84));
final _kbClean = Motion(
  anchor: Anchor.feet,
  implement: Implement.kettlebell,
  seconds: 1.3,
  start: _kbBottom,
  end: _kbRack,
);
final _kbSnatch = Motion(
  anchor: Anchor.feet,
  implement: Implement.kettlebell,
  seconds: 1.4,
  scale: .75,
  start: _kbBottom,
  end: _kbOverhead,
);
final _kbPress = Motion(
  anchor: Anchor.feet,
  implement: Implement.kettlebell,
  scale: .75,
  start: _kbRack,
  end: _kbOverhead,
);
// Rinnalleveto ja punnerrus: jalkojen välistä etuasentoon ja siitä ylös.
final _kbCleanPress = Motion(
  anchor: Anchor.feet,
  implement: Implement.kettlebell,
  seconds: 2.6,
  scale: .75,
  start: _kbBottom,
  mids: const [_kbRack],
  end: _kbOverhead,
);
// Työntö: polvikoukku, räjähdys, toinen polvikoukku kuulien alle kädet suorina ja nousu.
final _kbJerk = Motion(
  anchor: Anchor.feet,
  implement: Implement.kettlebell,
  seconds: 2.8,
  scale: .75,
  start: _kbRack,
  mids: const [
    Pose(thigh: 25, shin: -20, arm: 15, fore: 165, anchorAt: Offset(.5, _floor)),
    Pose(thigh: 25, shin: -20, arm: 178, fore: 180, anchorAt: Offset(.5, _floor)),
  ],
  end: _kbOverhead,
);
final _kbFrontSquat = _squat(lean: 18, armS: 15, foreS: 165, imp: Implement.kettlebell);
final _kbThruster = Motion(
  anchor: Anchor.feet,
  implement: Implement.kettlebell,
  seconds: 2.2,
  scale: .75,
  start: const Pose(torso: 160, thigh: 85, shin: -32, arm: 10, fore: 150, anchorAt: Offset(.5, _floor)),
  mids: const [_kbRack],
  end: _kbOverhead,
);
final _kbSingleLegRdl = Motion(
  anchor: Anchor.feet,
  implement: Implement.kettlebell,
  seconds: 2.6,
  start: const Pose(torso: 180, thigh: 3, shin: -3, thigh2: -5, shin2: -15, anchorAt: Offset(.55, _floor)),
  end: const Pose(torso: 95, thigh: 18, shin: -8, thigh2: -92, shin2: -92, anchorAt: Offset(.55, _floor)),
);
final _kbRow = _benchRow(Implement.kettlebell);
final _kbDoubleRow = _bentRow(imp: Implement.kettlebell, torso: 105);
final _kbFloorPress = _benchPress(floor: true, elbow: 76, armLen: .6, imp: Implement.kettlebell);
final _suitcase = Motion(
  anchor: Anchor.hip,
  implement: Implement.kettlebell,
  seconds: 0.9,
  start: const Pose(torso: 180, thigh: 22, shin: -5, thigh2: -18, shin2: -30, anchorAt: Offset(.5, .44)),
  end: const Pose(torso: 180, thigh: -18, shin: -30, thigh2: 22, shin2: -5, anchorAt: Offset(.5, .44)),
);
Motion _bridge({bool single = false}) => Motion(
  anchor: Anchor.hip,
  start: Pose(
    torso: -90,
    head: -108,
    thigh: 140,
    ankle: const Offset(.69, .915),
    foot: 90,
    thigh2: single ? 128 : null,
    shin2: single ? 128 : null,
    arm: 88,
    fore: 90,
    anchorAt: const Offset(.5, .89),
  ),
  end: Pose(
    torso: -65,
    head: -108,
    thigh: 115,
    ankle: const Offset(.69, .915),
    foot: 90,
    thigh2: single ? 115 : null,
    shin2: single ? 115 : null,
    arm: 85,
    fore: 88,
    anchorAt: const Offset(.472, .763),
  ),
);
final _glueBridge = _bridge();
// Pistoolikyykky: tukijalka koukistuu, toinen jalka suorana eteen.
final _pistol = Motion(
  anchor: Anchor.feet,
  seconds: 2.6,
  start: const Pose(torso: 180, arm: 90, fore: 90, thigh2: 30, shin2: 30, anchorAt: Offset(.45, _floor)),
  end: const Pose(
    torso: 140,
    thigh: 95,
    shin: -35,
    arm: 95,
    fore: 95,
    thigh2: 92,
    shin2: 92,
    anchorAt: Offset(.45, _floor),
  ),
);

// --- Kehonpaino ----------------------------------------------------------------
final _airSquat = Motion(
  anchor: Anchor.feet,
  start: const Pose(anchorAt: Offset(.5, _floor)),
  end: const Pose(torso: 145, thigh: 85, shin: -30, arm: 88, fore: 92, anchorAt: Offset(.5, _floor)),
);
final _jumpSquat = Motion(
  anchor: Anchor.feet,
  seconds: 1.2,
  scale: .68,
  start: const Pose(torso: 145, thigh: 85, shin: -32, arm: -45, fore: -40, foot: 90, anchorAt: Offset(.5, _floor)),
  end: const Pose(torso: 180, thigh: 2, shin: -4, arm: 150, fore: 160, foot: 35, anchorAt: Offset(.5, _floor - .13)),
);
// Sissy-kyykky: päkiöillä, vartalo ja reidet samassa linjassa, kädellä tuesta kiinni.
final _sissy = Motion(
  anchor: Anchor.feet,
  seconds: 2.6,
  props: [_post(.54, .36)],
  start: const Pose(arm: 30, fore: 40, foot: 35, hand: Offset(.54, .36), anchorAt: Offset(.42, .872)),
  end: const Pose(
    torso: 226,
    thigh: 46,
    shin: -58,
    arm: 80,
    fore: 110,
    foot: 20,
    hand: Offset(.54, .36),
    anchorAt: Offset(.42, .868),
  ),
);
final _reverseNordic = Motion(
  anchor: Anchor.feet,
  seconds: 2.8,
  start: const Pose(shin: -90, foot: -90, arm: 90, fore: 90, anchorAt: Offset(.36, .905)),
  end: const Pose(torso: 222, thigh: 42, shin: -90, foot: -90, arm: 110, fore: 110, anchorAt: Offset(.36, .905)),
);
final _declinePushUp = _bodyLine(
  up: 4,
  down: -11.5,
  ankle: const Offset(.08, .66),
  hand: const Offset(.86, .915),
  armLenEnd: .75,
  props: const [
    Prop(rect: Rect.fromLTRB(.02, .72, .26, .77)),
    Prop(rect: Rect.fromLTRB(.12, .77, .16, .92)),
  ],
);
final _pikePushUp = Motion(
  anchor: Anchor.feet,
  start: const Pose(
    torso: 45,
    thigh: -30,
    shin: -30,
    foot: 25,
    arm: 30,
    fore: 30,
    hand: Offset(.78, .915),
    anchorAt: Offset(.22, .868),
  ),
  end: const Pose(
    torso: 38,
    thigh: -42,
    shin: -42,
    foot: 25,
    arm: -30,
    fore: 45,
    hand: Offset(.78, .915),
    anchorAt: Offset(.22, .868),
  ),
);
// Käsilläseisontapunnerrus: selkä seinään päin, pää laskee lattian lähelle, kyynärpäät hieman eteen.
final _hspu = Motion(
  anchor: Anchor.feet,
  scale: .66,
  props: const [Prop(rect: Rect.fromLTRB(.6, -.3, .64, _floor))],
  start: const Pose(
    torso: 2,
    thigh: 178,
    shin: 178,
    foot: 200,
    arm: 0,
    fore: 0,
    hand: Offset(.51, .915),
    anchorAt: Offset(.55, -.165),
  ),
  end: const Pose(
    torso: 2,
    thigh: 178,
    shin: 178,
    foot: 200,
    arm: -50,
    fore: 30,
    hand: Offset(.51, .915),
    anchorAt: Offset(.55, -.005),
  ),
);
final _singleLegBridge = _bridge(single: true);
// Kantapäät liukuvat kohti pakaroita, lantio pysyy koholla.
final _bwLegCurl = Motion(
  anchor: Anchor.hip,
  start: const Pose(
    torso: -71,
    head: -108,
    thigh: 78,
    ankle: Offset(.9, .9),
    foot: 175,
    arm: 88,
    fore: 90,
    anchorAt: Offset(.44, .79),
  ),
  end: const Pose(
    torso: -65,
    head: -108,
    thigh: 115,
    ankle: Offset(.64, .9),
    foot: 135,
    arm: 85,
    fore: 88,
    anchorAt: Offset(.43, .763),
  ),
);
final _hollow = Motion(
  hold: true,
  anchor: Anchor.hip,
  seconds: 3,
  start: const Pose(torso: -103, thigh: 100, shin: 100, arm: -112, fore: -112, anchorAt: Offset(.5, .89)),
  end: const Pose(torso: -106, thigh: 103, shin: 103, arm: -115, fore: -115, anchorAt: Offset(.5, .89)),
);
// Dead bug: vastakkainen käsi ja jalka ojentuvat, toiset pysyvät ylhäällä.
final _deadBug = Motion(
  anchor: Anchor.hip,
  start: const Pose(
    torso: -90,
    head: -108,
    thigh: 180,
    shin: 90,
    thigh2: 180,
    shin2: 90,
    arm: 180,
    fore: 180,
    arm2: 180,
    fore2: 180,
    anchorAt: Offset(.55, .89),
  ),
  end: const Pose(
    torso: -90,
    head: -108,
    thigh: 180,
    shin: 90,
    thigh2: 95,
    shin2: 95,
    arm: 260,
    fore: 262,
    arm2: 180,
    fore2: 180,
    anchorAt: Offset(.55, .89),
  ),
);
// Y-T-W: vatsallaan, vartalo paikallaan, vain kädet nousevat.
final _ytw = Motion(
  anchor: Anchor.hip,
  start: const Pose(
    torso: 91,
    head: 95,
    thigh: -90,
    shin: -90,
    foot: -90,
    arm: 86,
    fore: 88,
    anchorAt: Offset(.44, .89),
  ),
  end: const Pose(
    torso: 91,
    head: 95,
    thigh: -90,
    shin: -90,
    foot: -90,
    arm: 112,
    fore: 114,
    anchorAt: Offset(.44, .89),
  ),
);
final _superman = Motion(
  anchor: Anchor.hip,
  start: const Pose(
    torso: 91,
    head: 95,
    thigh: -90,
    shin: -90,
    foot: -90,
    arm: 86,
    fore: 88,
    anchorAt: Offset(.44, .89),
  ),
  end: const Pose(torso: 102, thigh: -102, shin: -102, foot: -102, arm: 110, fore: 112, anchorAt: Offset(.44, .89)),
);
final _stepUp = Motion(
  anchor: Anchor.feet,
  props: const [Prop(rect: Rect.fromLTRB(.54, .745, .8, .92))],
  start: const Pose(
    torso: 168,
    thigh: 80,
    shin: -12,
    foot: 90,
    thigh2: -9,
    shin2: -11,
    foot2: 90,
    arm: 10,
    fore: 15,
    anchorAt: Offset(.62, .74),
  ),
  end: const Pose(
    torso: 180,
    thigh: 0,
    shin: 0,
    foot: 90,
    thigh2: 40,
    shin2: -50,
    foot2: 40,
    arm: -10,
    fore: 10,
    anchorAt: Offset(.62, .74),
  ),
);

// --- Kehonpaino: aloittelijan etenemiset -------------------------------------
final _inclinePushUp = _bodyLine(
  up: 44,
  down: 24,
  ankle: const Offset(.08, .868),
  hand: const Offset(.7, .62),
  arm: 0,
  fore: 35,
  armLenEnd: .6,
  props: const [
    Prop(rect: Rect.fromLTRB(.66, .63, .94, .68)),
    Prop(rect: Rect.fromLTRB(.86, .68, .9, .92)),
  ],
);
final _kneePushUp = Motion(
  anchor: Anchor.feet,
  start: const Pose(
    torso: 123,
    thigh: -57,
    shin: -100,
    arm: -10,
    fore: 25,
    hand: Offset(.8, .915),
    anchorAt: Offset(.09, .863),
  ),
  end: const Pose(
    torso: 101,
    thigh: -79,
    shin: -100,
    arm: -60,
    fore: 12,
    armLen: .75,
    hand: Offset(.8, .915),
    anchorAt: Offset(.09, .863),
  ),
);
final _negativePullUp = Motion(
  anchor: Anchor.hands,
  seconds: 3.5,
  scale: .68,
  props: _pullUpBar,
  start: _chinOver,
  end: _hang,
);
final _deadHang = Motion(
  hold: true,
  anchor: Anchor.hands,
  seconds: 3,
  scale: .68,
  props: _pullUpBar,
  start: _hang,
  end: const Pose(thigh: 12, shin: -73, arm: 178, fore: 180, anchorAt: _onBar),
);
// Lapaluuveto: kädet pysyvät suorina, vain hartiat laskevat korvista ja vartalo nousee vähän.
final _scapPull = Motion(
  anchor: Anchor.hands,
  seconds: 1.8,
  scale: .68,
  props: _pullUpBar,
  start: const Pose(thigh: 10, shin: -75, arm: 178, fore: 180, shrug: .05, anchorAt: _onBar),
  end: const Pose(torso: 176, thigh: 10, shin: -75, arm: 178, fore: 180, shrug: -.015, anchorAt: _onBar),
);
final _wallSit = Motion(
  hold: true,
  anchor: Anchor.feet,
  seconds: 3,
  props: const [Prop(rect: Rect.fromLTRB(.16, .2, .2, _floor))],
  start: const Pose(torso: 180, thigh: 90, shin: 0, arm: 0, fore: 0, anchorAt: Offset(.46, _floor)),
  end: const Pose(torso: 180, thigh: 91, shin: 0, arm: 0, fore: 0, anchorAt: Offset(.46, _floor)),
);
final _birdDog = Motion(
  anchor: Anchor.hip,
  seconds: 2.6,
  start: const Pose(
    torso: 103,
    shin: -90,
    foot: -90,
    thigh2: 0,
    shin2: -90,
    foot2: -90,
    arm2: 0,
    hand2: Offset(.665, .905),
    anchorAt: Offset(.37, .665),
  ),
  end: const Pose(
    torso: 103,
    shin: -90,
    foot: -90,
    thigh2: -92,
    shin2: -92,
    foot2: -45,
    arm: 95,
    fore: 95,
    arm2: 0,
    hand2: Offset(.665, .905),
    anchorAt: Offset(.37, .665),
  ),
);
final _mountainClimber = Motion(
  anchor: Anchor.hands,
  seconds: .9,
  start: const Pose(
    torso: 109.5,
    thigh: -60,
    ankle: Offset(.06, .868),
    foot: 15,
    thigh2: -70.5,
    ankle2: Offset(.06, .868),
    foot2: 15,
    anchorAt: Offset(.795, .915),
  ),
  // Polvi tuodaan eteen lattian yläpuolella.
  mids: const [
    Pose(
      torso: 101,
      thigh: 0,
      ankle: Offset(.3, .79),
      foot: 15,
      thigh2: -70.5,
      ankle2: Offset(.06, .868),
      foot2: 15,
      anchorAt: Offset(.795, .915),
    ),
  ],
  end: const Pose(
    torso: 109.5,
    thigh: 70,
    ankle: Offset(.47, .85),
    foot: 15,
    thigh2: -70.5,
    ankle2: Offset(.06, .868),
    foot2: 15,
    anchorAt: Offset(.795, .915),
  ),
);
// Karhukävely: polvet irti lattiasta, vastakkainen käsi ja jalka eteen.
final _bearCrawl = Motion(
  anchor: Anchor.hip,
  seconds: 1,
  start: const Pose(
    torso: 92,
    ankle: Offset(.17, .865),
    foot: 15,
    thigh2: 10,
    ankle2: Offset(.26, .865),
    foot2: 15,
    hand: Offset(.77, .912),
    arm2: -5,
    hand2: Offset(.67, .912),
    anchorAt: Offset(.42, .62),
  ),
  end: const Pose(
    torso: 92,
    ankle: Offset(.26, .865),
    foot: 15,
    thigh2: 0,
    ankle2: Offset(.17, .865),
    foot2: 15,
    hand: Offset(.67, .912),
    arm2: 5,
    hand2: Offset(.77, .912),
    anchorAt: Offset(.42, .62),
  ),
);

/// Liike -> animaatio. Liikkeet, joita sivukuva ei näytä hyvin (esim. vipunosto sivulle,
/// lonkan loitonnus), puuttuvat; niille näytetään vain tekniikkavinkit.

// --- Loput liikkeet (2026-11-07): sivukuvassa näkyvä pääliike; sivuttaiset liikkeet likimääräisinä ---
// Lonkan loitonnus ja lähennys edestä: istuen, polvet auki ja yhteen.
const _seatFront = [Prop(rect: Rect.fromLTRB(.38, .7, .62, .75)), Prop(rect: Rect.fromLTRB(.48, .75, .52, .92))];
const _kneesIn = Pose(
  thigh: 25,
  shin: 0,
  thigh2: -25,
  shin2: 0,
  thighLen: .3,
  ankle: Offset(.56, _floor),
  ankle2: Offset(.44, _floor),
  arm: 18,
  fore: 5,
  arm2: -18,
  fore2: -5,
  anchorAt: Offset(.5, .65),
);
const _kneesOut = Pose(
  thigh: 78,
  shin: 8,
  thigh2: -78,
  shin2: -8,
  thighLen: .75,
  ankle: Offset(.73, _floor),
  ankle2: Offset(.27, _floor),
  arm: 18,
  fore: 5,
  arm2: -18,
  fore2: -5,
  anchorAt: Offset(.5, .65),
);
final _hipAbduction = Motion(
  anchor: Anchor.hip,
  front: true,
  loadAt: LoadAt.knees,
  props: _seatFront,
  start: _kneesIn,
  end: _kneesOut,
);
final _hipAdduction = Motion(
  anchor: Anchor.hip,
  front: true,
  loadAt: LoadAt.knees,
  props: _seatFront,
  start: _kneesOut,
  end: _kneesIn,
);
final _nordic = Motion(
  anchor: Anchor.feet,
  seconds: 3,
  props: const [Prop(rect: Rect.fromLTRB(.12, .83, .17, .89))],
  start: const Pose(shin: -90, foot: -90, arm: 20, fore: 140, anchorAt: Offset(.14, .905)),
  end: const Pose(torso: 118, thigh: -62, shin: -90, foot: -90, arm: 25, fore: 35, anchorAt: Offset(.14, .905)),
);
// Kylkilankku kasvot katsojaan päin: kyynärpää hartian alla, kyynärvarsi kohti katsojaa, toinen käsi lantiolla.
final _sidePlank = Motion(
  hold: true,
  anchor: Anchor.feet,
  seconds: 3,
  start: const Pose(
    torso: 104,
    head: 98,
    thigh: -75,
    shin: -80,
    foot: 170,
    foreLen: .2,
    fore: 60,
    arm2: -120,
    fore2: -40,
    foreLen2: .8,
    anchorAt: Offset(.08, .9),
  ),
  end: const Pose(
    torso: 101,
    head: 98,
    thigh: -78.5,
    shin: -78.5,
    foot: 170,
    foreLen: .2,
    fore: 60,
    arm2: -120,
    fore2: -40,
    foreLen2: .8,
    anchorAt: Offset(.08, .9),
  ),
);
// Kööpenhamina: kylkilankku, ylempi jalka penkillä; lantio nousee ja alempi jalka vedetään penkin alle.
final _copenhagen = Motion(
  anchor: Anchor.feet,
  props: const [
    Prop(rect: Rect.fromLTRB(.02, .71, .24, .76)),
    Prop(rect: Rect.fromLTRB(.03, .76, .07, .92)),
  ],
  start: const Pose(
    torso: 110,
    head: 92,
    thigh: -109,
    shin: -109,
    foot: 170,
    thigh2: -84,
    shin2: -86,
    foot2: 170,
    arm: 18,
    fore: 60,
    foreLen: .2,
    arm2: -110,
    fore2: -40,
    foreLen2: .8,
    anchorAt: Offset(.14, .69),
  ),
  end: const Pose(
    torso: 87,
    head: 92,
    thigh: -93,
    shin: -93,
    foot: 170,
    thigh2: -77,
    shin2: -80,
    foot2: 170,
    fore: 60,
    foreLen: .2,
    arm2: -130,
    fore2: -40,
    foreLen2: .8,
    anchorAt: Offset(.14, .69),
  ),
);
// Kaapeliristikkäis edestä: kädet kaaressa sivuilta yhteen rinnan eteen.
final _cableCross = Motion(
  anchor: Anchor.hip,
  front: true,
  implement: Implement.cable,
  cableFrom: const Offset(.99, .02),
  cableFrom2: const Offset(.01, .02),
  start: const Pose(
    thigh: 6,
    shin: 6,
    thigh2: -6,
    shin2: -6,
    arm: 102,
    fore: 110,
    arm2: -102,
    fore2: -110,
    anchorAt: Offset(.5, .443),
  ),
  end: const Pose(
    thigh: 6,
    shin: 6,
    thigh2: -6,
    shin2: -6,
    arm: 55,
    fore: 120,
    arm2: -55,
    fore2: -120,
    armLen: .5,
    foreLen: -.72,
    anchorAt: Offset(.5, .443),
  ),
);
final _peckDeck = Motion(
  anchor: Anchor.hip,
  front: true,
  implement: Implement.machine,
  props: const [
    ..._seatFront,
    Prop(rect: Rect.fromLTRB(.45, .28, .55, .7)),
  ],
  start: const Pose(
    thigh: 35,
    shin: 0,
    thigh2: -35,
    shin2: 0,
    thighLen: .35,
    arm: 82,
    fore: 88,
    arm2: -82,
    fore2: -88,
    anchorAt: Offset(.5, .625),
  ),
  end: const Pose(
    thigh: 35,
    shin: 0,
    thigh2: -35,
    shin2: 0,
    thighLen: .35,
    arm: 75,
    fore: 88,
    arm2: -75,
    fore2: -88,
    armLen: .35,
    foreLen: -.65,
    anchorAt: Offset(.5, .625),
  ),
);
// Käsipainoaukaisu pään suunnasta: selinmakuulla penkillä, kädet kaaressa sivuille hartioiden tasolle.
const _flyLegs = Pose(thigh: 55, shin: 0, thigh2: -55, shin2: 0);
final _dbFly = Motion(
  anchor: Anchor.hip,
  front: true,
  implement: Implement.dumbbell,
  props: const [
    Prop(rect: Rect.fromLTRB(.4, .64, .6, .69)),
    Prop(rect: Rect.fromLTRB(.48, .69, .52, .92)),
  ],
  start: Pose(
    torsoLen: .05,
    thigh: _flyLegs.thigh,
    shin: 0,
    thigh2: _flyLegs.thigh2,
    shin2: 0,
    thighLen: .55,
    arm: 176,
    fore: 184,
    arm2: -176,
    fore2: -184,
    anchorAt: const Offset(.5, .6),
  ),
  end: Pose(
    torsoLen: .05,
    thigh: _flyLegs.thigh,
    shin: 0,
    thigh2: _flyLegs.thigh2,
    shin2: 0,
    thighLen: .55,
    arm: 88,
    fore: 108,
    arm2: -88,
    fore2: -108,
    anchorAt: const Offset(.5, .6),
  ),
);
// Olankohautus edestä: kädet suorina, vain hartiat nousevat.
final _shrug = Motion(
  anchor: Anchor.hip,
  front: true,
  implement: Implement.dumbbell,
  seconds: 1.8,
  start: _standFront(arm: 8, fore: 4),
  end: _standFront(arm: 8, fore: 4, shrug: .055),
);

/// Seisova etukuva; vasen puoli peilataan, ellei sitä anneta.
Pose _standFront({
  required double arm,
  required double fore,
  double? arm2,
  double? fore2,
  double shrug = 0,
  double foreLen = 1,
  double? foreLen2,
}) => Pose(
  thigh: 5,
  shin: 5,
  thigh2: -5,
  shin2: -5,
  arm: arm,
  fore: fore,
  arm2: arm2 ?? -arm,
  fore2: fore2 ?? -fore,
  shrug: shrug,
  foreLen: foreLen,
  foreLen2: foreLen2,
  anchorAt: const Offset(.5, .442),
);
// Australialainen leuanveto: kasvot ylöspäin tangon alla, kantapäät lattialla, rinta tankoon.
final _invertedRow = _bodyLine(
  up: 5,
  down: 23,
  ankle: const Offset(.06, .895),
  hand: const Offset(.79, .52),
  arm: 180,
  fore: 180,
  armEnd: -40,
  foreEnd: 155,
  armLenEnd: .6,
  foot: 175,
  props: [
    _post(.79, .52),
    const Prop(barFrom: Offset(.76, .52), barTo: Offset(.82, .52)),
  ],
);
Motion _raise({double toArm = 92, Implement imp = Implement.dumbbell}) => Motion(
  anchor: Anchor.feet,
  implement: imp,
  start: const Pose(anchorAt: Offset(.5, _floor)),
  end: Pose(arm: toArm, fore: toArm + 5, anchorAt: const Offset(.5, _floor)),
);
final _lateralRaise = Motion(
  anchor: Anchor.hip,
  front: true,
  implement: Implement.dumbbell,
  start: _standFront(arm: 8, fore: 14),
  end: _standFront(arm: 84, fore: 94),
);
final _frontRaise = _raise(toArm: 92);
// Takaolkavipunosto edestä: vartalo kumarassa kohti katsojaa, kädet sivuille.
final _rearDelt = Motion(
  anchor: Anchor.hip,
  front: true,
  implement: Implement.dumbbell,
  start: const Pose(
    torsoLen: .3,
    thigh: 14,
    ankle: Offset(.57, _floor),
    thigh2: -14,
    ankle2: Offset(.43, _floor),
    arm: 0,
    fore: 0,
    arm2: 0,
    fore2: 0,
    anchorAt: Offset(.5, .47),
  ),
  end: const Pose(
    torsoLen: .3,
    thigh: 14,
    ankle: Offset(.57, _floor),
    thigh2: -14,
    ankle2: Offset(.43, _floor),
    arm: 84,
    fore: 92,
    arm2: -84,
    fore2: -92,
    anchorAt: Offset(.5, .47),
  ),
);
final _cableLateral = Motion(
  anchor: Anchor.hip,
  front: true,
  implement: Implement.cable,
  cableFrom: const Offset(.14, .89),
  start: _standFront(arm: 4, fore: -6, arm2: -12, fore2: -6),
  end: _standFront(arm: 84, fore: 92, arm2: -12, fore2: -6),
);
// Pystysoutu edestä: kyynärpäät johtavat ylös ja ulos, enintään hartioiden korkeudelle.
final _uprightRow = Motion(
  anchor: Anchor.hip,
  front: true,
  implement: Implement.barbell,
  start: _standFront(arm: 6, fore: 0),
  end: _standFront(arm: 92, fore: -55),
);
// Face pull: talja kasvojen korkeudella tai hieman pään yläpuolella. Köysi vedetään otsaa kohti, kyynärpäät
// korkealla ja ulos; kädet erkanevat korvien viereen (ulkokierto) kuin laittaisi aurinkolasit päähän.
// Lopussa olkavarsi osoittaa sivulle ja taakse, joten sivukuvassa se näkyy lyhyenä.
final _facePull = Motion(
  anchor: Anchor.feet,
  implement: Implement.cable,
  cableFrom: const Offset(.95, .05),
  straightHands: true,
  start: const Pose(torso: 178, thigh: 10, shin: -10, arm: 115, fore: 115, anchorAt: Offset(.4, _floor)),
  end: const Pose(torso: 180, thigh: 10, shin: -10, arm: -100, armLen: .3, fore: 168, anchorAt: Offset(.4, _floor)),
);
// Ulkokierto edestä: kyynärpää kyljessä, kyynärvarsi kääntyy vatsan edestä ulos.
final _externalRotation = Motion(
  anchor: Anchor.hip,
  front: true,
  implement: Implement.cable,
  cableFrom: const Offset(.06, .32),
  start: _standFront(arm: 4, fore: 90, arm2: -12, fore2: -6, foreLen: -.85, foreLen2: 1),
  end: _standFront(arm: 4, fore: 90, arm2: -12, fore2: -6, foreLen: .85, foreLen2: 1),
);
final _concentrationCurl = Motion(
  anchor: Anchor.hip,
  implement: Implement.dumbbell,
  props: const [_seat, _seatPost],
  start: const Pose(
    torso: 132,
    thigh: 90,
    arm: 3,
    fore: 3,
    thigh2: 90,
    shin2: 0,
    arm2: 20,
    fore2: 0,
    anchorAt: Offset(.4, .68),
  ),
  end: const Pose(
    torso: 132,
    thigh: 90,
    arm: 5,
    fore: 150,
    thigh2: 90,
    shin2: 0,
    arm2: 20,
    fore2: 0,
    anchorAt: Offset(.4, .68),
  ),
);
// Ranneliikkeet: kyynärvarsi pysyy reiden päällä, vain kämmen liikkuu.
Motion _wrist(double a, double b) {
  Pose pose(double palm) => Pose(
    torso: 122,
    thigh: 90,
    arm: -30,
    fore: 90,
    hand: const Offset(.7, .645),
    palm: palm,
    anchorAt: const Offset(.4, .68),
  );
  return Motion(
    anchor: Anchor.hip,
    implement: Implement.dumbbell,
    seconds: 1.8,
    props: const [_seat, _seatPost],
    start: pose(a),
    end: pose(b),
  );
}

final _wristCurl = _wrist(35, 150);
final _wristExt = _wrist(45, 135);
// Ab wheel: polviltaan, rulla lattiaa pitkin eteen; selkä ei notkahda.
final _abWheel = Motion(
  anchor: Anchor.feet,
  implement: Implement.wheel,
  seconds: 2.8,
  scale: .75,
  start: const Pose(
    torso: 108,
    shin: -90,
    foot: -90,
    arm: 5,
    fore: 5,
    hand: Offset(.52, .875),
    anchorAt: Offset(-.03, .905),
  ),
  end: const Pose(
    torso: 98,
    thigh: -55,
    shin: -90,
    foot: -90,
    arm: 65,
    fore: 65,
    hand: Offset(.985, .875),
    anchorAt: Offset(-.03, .905),
  ),
);
// Pallof: talja on sivulla (kuvassa kauempana takana), kahva painetaan rinnalta suoraan eteen.
final _pallof = Motion(
  anchor: Anchor.feet,
  implement: Implement.cable,
  cableFrom: const Offset(.72, .16),
  start: const Pose(thigh: 8, shin: -8, arm: -20, fore: 100, hand: Offset(.57, .27), anchorAt: Offset(.45, _floor)),
  end: const Pose(thigh: 8, shin: -8, arm: 75, fore: 85, hand: Offset(.75, .22), anchorAt: Offset(.45, _floor)),
);
// Venäläinen twisti edestä: istuen taakse nojaten, kädet kylkeä kohti puolelta toiselle.
const _twistSeat = Pose(
  torsoLen: .8,
  thigh: 160,
  thighLen: .55,
  ankle: Offset(.6, .915),
  thigh2: -160,
  ankle2: Offset(.4, .915),
  arm: 0,
  fore: -85,
  arm2: -80,
  fore2: 40,
  hand: Offset(.32, .7),
  hand2: Offset(.32, .7),
  anchorAt: Offset(.5, .8),
);
final _russianTwist = Motion(
  anchor: Anchor.hip,
  front: true,
  seconds: 1.6,
  start: _twistSeat,
  end: const Pose(
    torsoLen: .8,
    thigh: 160,
    thighLen: .55,
    ankle: Offset(.6, .915),
    thigh2: -160,
    ankle2: Offset(.4, .915),
    arm: 80,
    fore: -40,
    arm2: 0,
    fore2: 85,
    hand: Offset(.68, .7),
    hand2: Offset(.68, .7),
    anchorAt: Offset(.5, .8),
  ),
);
final _cableCrunch = Motion(
  anchor: Anchor.feet,
  implement: Implement.cable,
  cableFrom: const Offset(.58, -.05),
  start: const Pose(
    torso: 170,
    shin: -90,
    foot: -90,
    arm: 90,
    fore: 215,
    hand: Offset(.47, .27),
    anchorAt: Offset(.14, .905),
  ),
  mids: const [
    Pose(
      torso: 130,
      head: 120,
      thigh: 4,
      shin: -90,
      foot: -90,
      arm: 50,
      fore: 180,
      hand: Offset(.68, .42),
      anchorAt: Offset(.14, .905),
    ),
  ],
  end: const Pose(
    torso: 88,
    head: 60,
    thigh: 8,
    shin: -90,
    foot: -90,
    arm: 15,
    fore: 140,
    hand: Offset(.74, .73),
    anchorAt: Offset(.14, .905),
  ),
);
// Ojentajaojennus: otsa laskee tangolle, kyynärpäät taipuvat sen alapuolelle.
final _bwTricepsExt = _bodyLine(
  up: 42,
  down: 23,
  hand: const Offset(.86, .56),
  arm: 30,
  fore: 65,
  armEnd: 20,
  foreEnd: 150,
  props: [
    _post(.86, .56),
    const Prop(barFrom: Offset(.83, .56), barTo: Offset(.89, .56)),
  ],
);
// Kehonpainohauiskääntö: kasvot ylöspäin, olkavarret pysyvät ylhäällä ja otsa nousee käsiin.
final _bwCurl = _bodyLine(
  up: 8.5,
  down: 25,
  ankle: const Offset(.03, .895),
  hand: const Offset(.82, .47),
  arm: 175,
  fore: 175,
  armEnd: 175,
  foreEnd: 50,
  foot: 175,
  props: [
    _post(.82, .47),
    const Prop(barFrom: Offset(.79, .47), barTo: Offset(.85, .47)),
  ],
);
// Burpee: hypystä kyykkyyn, kädet lattiaan ja jalat taakse lankkuun (ja takaisin).
final _burpee = Motion(
  anchor: Anchor.feet,
  seconds: 2.4,
  scale: .72,
  start: const Pose(arm: 165, fore: 172, foot: 40, anchorAt: Offset(.62, .82)),
  mids: const [
    Pose(
      torso: 118,
      thigh: 108,
      shin: -35,
      arm: 0,
      fore: 5,
      foot: 90,
      hand: Offset(.8, .915),
      anchorAt: Offset(.62, .92),
    ),
  ],
  end: const Pose(
    torso: 109.5,
    thigh: -70.5,
    shin: -70.5,
    foot: 15,
    hand: Offset(.8, .915),
    anchorAt: Offset(.06, .868),
  ),
);
final _renegade = Motion(
  anchor: Anchor.feet,
  implement: Implement.kettlebell,
  bothLoads: true,
  start: const Pose(
    torso: 115,
    thigh: -65,
    shin: -65,
    arm: -15,
    fore: 20,
    arm2: 0,
    hand: Offset(.77, .845),
    hand2: Offset(.79, .845),
    foot: 20,
    anchorAt: Offset(.06, .868),
  ),
  end: const Pose(
    torso: 115,
    thigh: -65,
    shin: -65,
    arm: -75,
    fore: 5,
    hand: Offset(.66, .66),
    arm2: 0,
    hand2: Offset(.79, .845),
    foot: 20,
    anchorAt: Offset(.06, .868),
  ),
);
// Turkkilainen ylösnousu: selinmakuulta istumaan käden varaan, polviseisontaan ja seisomaan; kuula koko ajan ylhäällä.
final _getUp = Motion(
  anchor: Anchor.hip,
  implement: Implement.kettlebell,
  seconds: 5,
  scale: .72,
  start: const Pose(
    torso: -90,
    head: -108,
    thigh: 130,
    ankle: Offset(.68, _floor),
    foot: 90,
    thigh2: 90,
    ankle2: Offset(.91, .9),
    foot2: 170,
    arm: 180,
    fore: 180,
    arm2: 88,
    fore2: 88,
    anchorAt: Offset(.43, .89),
  ),
  mids: const [
    // Kyynärpään varaan
    Pose(
      torso: -115,
      thigh: 130,
      ankle: Offset(.68, _floor),
      foot: 90,
      thigh2: 90,
      ankle2: Offset(.91, .9),
      foot2: 170,
      arm: 180,
      fore: 180,
      arm2: 15,
      fore2: 90,
      hand2: Offset(.355, .905),
      anchorAt: Offset(.43, .89),
    ),
    Pose(
      torso: -145,
      thigh: 130,
      ankle: Offset(.68, _floor),
      foot: 90,
      thigh2: 90,
      ankle2: Offset(.91, .9),
      foot2: 170,
      arm: 180,
      fore: 180,
      arm2: -40,
      fore2: 5,
      hand2: Offset(.14, .905),
      anchorAt: Offset(.43, .89),
    ),
    Pose(
      torso: -180,
      thigh: 90,
      ankle: Offset(.68, _floor),
      foot: 90,
      thigh2: 0,
      ankle2: Offset(.2, .9),
      foot2: -90,
      arm: 180,
      fore: 180,
      arm2: -10,
      fore2: 0,
      anchorAt: Offset(.44, .67),
    ),
  ],
  end: const Pose(
    torso: -180,
    ankle: Offset(.68, _floor),
    foot: 90,
    thigh2: 0,
    ankle2: Offset(.64, _floor),
    foot2: 90,
    arm: 180,
    fore: 180,
    arm2: -10,
    fore2: 0,
    anchorAt: Offset(.66, .442),
  ),
);
// Tuulimylly edestä: kuula suoralla kädellä ylhäällä, vartalo kallistuu sivulle ja alempi käsi laskee jalan viereen.
final _windmill = Motion(
  anchor: Anchor.hip,
  front: true,
  implement: Implement.kettlebell,
  seconds: 3,
  scale: .75,
  start: const Pose(
    thigh: 10,
    ankle: Offset(.63, _floor),
    thigh2: -10,
    ankle2: Offset(.37, _floor),
    arm: 180,
    fore: 180,
    arm2: -8,
    fore2: 0,
    anchorAt: Offset(.5, .455),
  ),
  end: const Pose(
    torso: 255,
    thigh: 0,
    ankle: Offset(.63, _floor),
    thigh2: -20,
    ankle2: Offset(.37, _floor),
    arm: 180,
    fore: 180,
    arm2: 5,
    fore2: 5,
    anchorAt: Offset(.57, .46),
  ),
);

final _kbHighPull = _sumoStance(pull: true);
final _kbCurl = _curl(imp: Implement.kettlebell);
final _kbLunge = _lunge(imp: Implement.kettlebell);

final Map<String, Motion> exerciseMotions = {
  'Takakyykky': _backSquat,
  'Low bar -kyykky': _lowBar,
  'Box-kyykky': _boxSquat,
  'Smith-kyykky': _backSquat,
  'Hack-kyykky': _hackSquat,
  'Etukyykky': _frontSquat,
  'Goblet-kyykky': _goblet,
  'Maastaveto': _conventional,
  'Sumomaastaveto': _sumo,
  'Rack pull': _rackPull,
  'Romanialainen maastaveto': _rdl,
  'Suorin jaloin maastaveto': _stiffLeg,
  'Good morning': _goodMorning,
  'Penkkipunnerrus': _bench,
  'Taukopenkki': _bench,
  'Kapea penkki': _closeGrip,
  'Kapea taukopenkki': _closeGrip,
  'Lattiapunnerrus': _floorPress,
  'Käsipainopenkki': _dbBench,
  'Rintaprässi laitteessa': _machineChestPress,
  'Vinopenkki': _incline,
  'Vinopenkki tauolla': _incline,
  'Smith-vinopenkki': _incline,
  'Vinokäsipainopenkki': _dbIncline,
  'Pystypunnerrus': _press,
  'Push press': _pushPress,
  'Käsipainopystypunnerrus': _dbPress,
  'Arnold-punnerrus': _dbPress,
  'Olkapääprässi laitteessa': _machinePress,
  'Dipit': _dips,
  'Penkkidipit': _benchDips,
  'Punnerrus': _pushUp,
  'Kulmasoutu': _barbellRow,
  'Pendlay-soutu': _pendlay,
  'T-tankosoutu': _barbellRow,
  'Käsipainosoutu': _dbRow,
  'Rintatuettu kulmasoutu käsipainoilla': _chestSupportedRow,
  'Alatalja': _seatedRow,
  'Soutu laitteessa': _machineRow,
  'Leuanveto': _pullUp,
  'Leuanveto vastaotteella': _pullUp,
  'Ylätalja': _latPulldown,
  'Suorin käsin ylätalja': _straightArm,
  'Selän ojennus': _hyperext,
  'Hauiskääntö tangolla': _bbCurl,
  'Hauiskääntö käsipainoilla': _dbCurl,
  'Vasarakääntö': _dbCurl,
  'Hauiskääntö taljassa': _cableCurl,
  'Scott-kääntö': _preacher,
  'Ojentajapunnerrus taljassa': _pushdown,
  'Ranskalainen punnerrus': _skullcrusher,
  'Ojentajapunnerrus pään yli': _overheadExt,
  'Jalkaprässi': _legPress,
  'Reiden ojennus': _legExt,
  'Reiden koukistus': _legCurl,
  'Reiden koukistus istuen': _seatedLegCurl,
  'Pohjenousu seisten': _calfStanding,
  'Pohjenousu istuen': _calfSeated,
  'Hip thrust': _hipThrust,
  'Askelkyykky': _lungeDb,
  'Askelkyykkykävely': _lungeDb,
  'Bulgarialainen askelkyykky': _bulgarian,
  'Farmer walk': _walk,
  'Farmer walk hex barilla': _walk,
  'Lankku': _plank,
  'Vatsarutistus': _crunch,
  'Jalannosto roikkuen': _hangingRaise,
  'Kahvakuulaheilautus': _kbSwing,
  'Yhden käden heilautus': _kbSwing,
  'Kahvakuulamaastaveto': _kbDeadlift,
  'Kahvakuulan rinnalleveto': _kbClean,
  'Rinnalleveto ja punnerrus': _kbCleanPress,
  'Kahvakuulatempaus': _kbSnatch,
  'Kahvakuulapystypunnerrus': _kbPress,
  'Lonkan loitonnus': _hipAbduction,
  'Lonkan lähennys': _hipAdduction,
  'Nordic hamstring': _nordic,
  'Kööpenhaminan lähennys': _copenhagen,
  'Kaapeliristikkäis': _cableCross,
  'Peck deck': _peckDeck,
  'Käsipainoaukaisu': _dbFly,
  'Olankohautus': _shrug,
  'Australialainen leuanveto': _invertedRow,
  'Vipunosto sivulle': _lateralRaise,
  'Vipunosto eteen': _frontRaise,
  'Takaolkavipunosto': _rearDelt,
  'Pystysoutu': _uprightRow,
  'Face pull': _facePull,
  'Vipunosto taljassa': _cableLateral,
  'Ulkokierto taljassa': _externalRotation,
  'Keskittynyt hauiskääntö': _concentrationCurl,
  'Ranteen koukistus': _wristCurl,
  'Ranteen ojennus': _wristExt,
  'Ab wheel': _abWheel,
  'Pallof press': _pallof,
  'Venäläinen twisti': _russianTwist,
  'Kaapelirutistus': _cableCrunch,
  'Kylkilankku': _sidePlank,
  'Ojentajaojennus kehonpainolla': _bwTricepsExt,
  'Kehonpainohauiskääntö': _bwCurl,
  'Burpee': _burpee,
  'Renegade-soutu': _renegade,
  'Turkkilainen ylösnousu': _getUp,
  'Tuulimylly': _windmill,
  'Kahvakuulan etukyykky': _kbFrontSquat,
  'Kahvakuulan sumomaastaveto': _kbSumo,
  'Kahvakuulan sumoveto': _kbHighPull,
  'Kahvakuulahauiskääntö': _kbCurl,
  'Kahvakuula-askelkyykky': _kbLunge,
  'Lentokone': _kbSingleLegRdl,
  'Tuplakahvakuulaheilautus': _kbSwing,
  'Tuplakahvakuulamaastaveto': _kbDeadlift,
  'Tuplakahvakuulan rinnalleveto': _kbClean,
  'Tuplakahvakuulapystypunnerrus': _kbPress,
  'Tuplakahvakuulatyöntö': _kbJerk,
  'Tuplakahvakuulan rinnalleveto ja punnerrus': _kbCleanPress,
  'Tuplakahvakuulasoutu': _kbDoubleRow,
  'Tuplakahvakuulalattiapunnerrus': _kbFloorPress,
  'Tuplakahvakuula-askelkyykky': _lungeDb,
  'Kahvakuula-thruster': _kbThruster,
  'Yhden jalan maastaveto': _kbSingleLegRdl,
  'Kahvakuulasoutu': _kbRow,
  'Kahvakuulalattiapunnerrus': _kbFloorPress,
  'Matkalaukkukanto': _suitcase,
  'Lantionnosto': _glueBridge,
  'Pistoolikyykky': _pistol,
  'Kyykky kehonpainolla': _airSquat,
  'Hyppykyykky': _jumpSquat,
  'Sissy-kyykky': _sissy,
  'Käänteinen nordic': _reverseNordic,
  'Askelnousu': _stepUp,
  'Jalat koholla punnerrus': _declinePushUp,
  'Timanttipunnerrus': _pushUp,
  'Pike-punnerrus': _pikePushUp,
  'Käsilläseisontapunnerrus': _hspu,
  'Yhden jalan lantionnosto': _singleLegBridge,
  'Reiden koukistus kehonpainolla': _bwLegCurl,
  'Veneasento': _hollow,
  'Dead bug': _deadBug,
  'Y-T-W-nostot makuulla': _ytw,
  'Superman-nosto': _superman,
  'Vinopunnerrus': _inclinePushUp,
  'Polvipunnerrus': _kneePushUp,
  'Negatiivinen leuanveto': _negativePullUp,
  'Kuminauhaleuanveto': _pullUp,
  'Roikunta': _deadHang,
  'Lapaluuveto roikkuen': _scapPull,
  'Seinäistunta': _wallSit,
  'Lintukoira': _birdDog,
  'Vuorikiipeilijä': _mountainClimber,
  'Karhukävely': _bearCrawl,
  'Yhden jalan pohjenousu': _calfSingle,
};
