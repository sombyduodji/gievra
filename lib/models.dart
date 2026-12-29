import 'hr_calc.dart';

import 'dart:convert';

import 'exercises.dart';
import 'l10n.dart' as l10n;

/// Yksi sarja: paino, toistot, valinnainen RPE ja ennätysmerkintä.
class SetEntry {
  double kg;
  int reps;
  double? rpe;
  bool pr;

  /// Toistoja varastossa: 0 = ei yhtään, 1 = 1–2, 3 = 3 tai enemmän. null = ei merkitty.
  int? rir;

  /// Lämmittelysarja: ei lasketa volyymiin, ennätyksiin eikä painoehdotuksiin. Tiedostossa "(lämmittely)".
  bool warmup;

  /// Sarjan tyyppi: null tavallinen, [dropSet] (pudotussarjan jatko: kevyempi paino heti ilman taukoa) tai
  /// [amrapSet] (niin monta toistoa kuin jaksaa). Tiedostossa "(pudotus)" / "(amrap)".
  String? kind;
  SetEntry(this.kg, this.reps, {this.rpe, this.pr = false, this.rir, this.warmup = false, this.kind});
}

const dropSet = 'pudotus';
const amrapSet = 'amrap';

const rirLabels = {0: '0', 1: '1-2', 3: '3+'};

/// Vaihtaa treenin liikkeen toiseksi (sarjat säilyvät) ja päivittää nimen kaikkialla treenissä: tehdyt, fiilikset,
/// liian raskaat, ohitetut ja supersarjat (esim. Farmer walk → Farmer walk hex barilla, käyttäjä 15.11.).
void renameExercise(Workout w, ExerciseEntry e, String to) {
  final from = e.name;
  final i = w.exercises.indexOf(e);
  if (i < 0 || from == to) return;
  w.exercises[i] = ExerciseEntry(to, e.sets);
  if (w.moveFeeling.remove(from) case final v?) w.moveFeeling[to] = v;
  for (final set in [w.tooHeavy, w.doneMoves, w.skipMoves]) {
    if (set.remove(from)) set.add(to);
  }
  for (final g in w.supersets) {
    for (var j = 0; j < g.length; j++) {
      if (g[j] == from) g[j] = to;
    }
  }
}

class ExerciseEntry {
  final String name;
  final List<SetEntry> sets;
  ExerciseEntry(this.name, [List<SetEntry>? sets]) : sets = sets ?? [];

  /// Työsarjat (ilman lämmittelysarjoja).
  List<SetEntry> get workSets => sets.where((s) => !s.warmup).toList();
}

class Warmup {
  String equipment;
  int minutes;
  Warmup(this.equipment, this.minutes);
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Kalenteripäivien lisäys (Duration ei kelpaa: kesäaikasiirtymä siirtää kellonaikaa).
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Sama kellonaika [n] päivää myöhemmin (yön yli): 24 tuntia ei riitä kesäaikasiirtymän päivänä (23.30–00.10 oli
/// 100 min; yötesti 3.12.).
DateTime sameClock(DateTime d, int n) => DateTime(d.year, d.month, d.day + n, d.hour, d.minute, d.second);

/// Kalenteripäiviä [from]-päivästä [to]-päivään. UTC-päivinä: paikallisella ajalla kesäaikaan siirtymän viikolla
/// erotus on 71 h ja `inDays` yhtä liian pieni (3 päivää vanha yö näkyi "viime yönä").
int daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// ISO-viikkonumero. Lasketaan UTC-päivinä: paikallisella ajalla kesäajan tunti katosi erotuksesta, ja vuosina,
/// joiden 1.1. on torstai (esim. 2026), kesäajan viikot näkyivät yhtä pienempinä (koodikatselmus 17.11.).
int isoWeek(DateTime d) {
  final day = DateTime.utc(d.year, d.month, d.day);
  final thursday = day.add(Duration(days: 4 - day.weekday));
  return thursday.difference(DateTime.utc(thursday.year, 1, 1)).inDays ~/ 7 + 1;
}

/// Uinnin vauhti näytössä 100 metrille (☰ → Asetukset → Harjoittelu, käyttäjä 15.11.). Tiedostoon aina /km.
bool swimPer100 = false;

/// Näytetäänkö lajin vauhti 100 metrille (uinti, kun asetus on päällä).
bool pacePer100(String? activity) => swimPer100 && activity == 'Uinti';

/// Vauhti näytölle lajin mukaan: ("1:52", "min/100 m") tai ("5:06", "min/km").
(String, String) paceParts(double secPerKm, String? activity) =>
    pacePer100(activity) ? (fmtPace(secPerKm / 10), 'min/100 m') : (fmtPace(secPerKm), 'min/km');

/// Vauhti tekstinä: "5:06 min/km" tai [short] "5:06 /km" (uinnissa asetuksen mukaan /100 m).
String paceText(double secPerKm, String? activity, {bool short = false}) {
  final (v, u) = paceParts(secPerKm, activity);
  return '$v ${short ? u.substring(3) : u}';
}

/// Vauhti (s/km) muotoon 5:06.
String fmtPace(double secPerKm) {
  final s = secPerKm.round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Kesto sekunteina muotoon 25:31 tai 1:05:09.
/// Tarkasta ajasta tallennettavat minuutit: pyöristys, mutta vähintään 1, kun aikaa on. Tiedoston
/// "duration: N min" pysyy järkevänä myös vanhemmille versioille (ne eivät tunne lyhyttä "time:"-aikaa
/// kaikissa lajeissa); tämä versio käyttää tarkkaa aikaa aina, kun se on.
int minutesFromSeconds(int secs) => secs <= 0 ? 0 : ((secs / 60).round() < 1 ? 1 : (secs / 60).round());

String fmtDurationSec(int sec) {
  final h = sec ~/ 3600, m = (sec % 3600) ~/ 60, s = sec % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
}

/// "25:31", "1:05:09" tai "45" (minuutteja) -> sekunteja.
int? parseDurationSec(String text) {
  final t = text.trim();
  if (t.isEmpty) return null;
  final parts = t.split(RegExp(r'[:.]')).map((p) => int.tryParse(p.trim())).toList();
  if (parts.any((p) => p == null || p < 0)) return null;
  final p = parts.cast<int>();
  if (p.length == 1) return p[0] * 60;
  if (p.length == 2) return p[1] < 60 ? p[0] * 60 + p[1] : null;
  if (p.length == 3) return p[1] < 60 && p[2] < 60 ? p[0] * 3600 + p[1] * 60 + p[2] : null;
  return null;
}

class Workout {
  DateTime date;
  String title;
  Warmup? warmup;
  final List<ExerciseEntry> exercises;
  String notes;
  double? bodyweight;
  DateTime? started; // aloitusaika (kello siellä, missä treeni tehtiin)

  /// Aikavyöhyke aloitushetkellä minuutteina UTC:stä, tiedostossa "zone: +02:00" (käyttäjä 3.12.: matkustus).
  /// Päivä ja kellonaika näkyvät aina sellaisina kuin ne olivat treenatessa; vyöhykkeestä tiedetään oikea hetki, kun
  /// verrataan Health Connectiin, GPS-reittiin tai nykyhetkeen. null = vanha tiedosto: puhelimen vyöhyke.
  int? zone;

  /// Aloitus hetkenä [t] puhelimen nykyisellä vyöhykkeellä (ajanotto, GPS, Health Connect, käsin kirjattu uusi).
  void setStart(DateTime t) {
    started = t;
    zone = t.timeZoneOffset.inMinutes;
    // DateTime laskee kenttänsä vasta luettaessa: lukitaan kellonaika nyt, vaikka vyöhyke vaihtuisi kesken treenin.
    final _ = t.hour;
  }

  /// Tiedoston kellonaika, jota puhelimen vyöhykkeellä ei ole (kesäaikaan siirtymisen puuttuva tunti, kun treeni tehtiin
  /// toisella vyöhykkeellä): DateTime siirtäisi sen tunnilla eteenpäin, ja tallennus muuttaisi tiedoston kellonajan
  /// (yötesti 4.12.). Pätee, kunnes [started] vaihdetaan.
  DateTime? _gapOf;
  int _gapHour = 0, _gapMinute = 0;

  /// Aloituksen kellonaika (tunti, minuutti) treenin omalla vyöhykkeellä.
  (int, int)? get startClock {
    final s = started;
    if (s == null) return null;
    return identical(s, _gapOf) ? (_gapHour, _gapMinute) : (s.hour, s.minute);
  }

  /// Aloituksen kellonaika muokattuna ([date]-päivänä tai [dayOffset] päivää siitä, treenin vyöhyke ennallaan).
  /// Kellonaika säilyy, vaikka sitä ei olisi puhelimen vyöhykkeellä (yötesti 5.12.: Muokkaa kestoa kirjoitti
  /// tiedostoon 04:30, kun siinä oli 03:30). Kaikki aloitusajan muokkaukset ja tiedoston luku kulkevat tätä kautta.
  void setStartClock(int h, int m, {int dayOffset = 0}) {
    final s = started = DateTime(date.year, date.month, date.day + dayOffset, h, m);
    // Päivä UTC:nä: keskiyön siirto (esim. Chile) tekisi paikallisesta keskiyöstä väärän päivän.
    final day = DateTime.utc(date.year, date.month, date.day + dayOffset).day;
    if (s.hour != h || s.minute != m || s.day != day) {
      _gapOf = s;
      _gapHour = h;
      _gapMinute = m;
    }
  }

  /// Minuutit, jotka [started]-kentän kellonaikaan (ja siitä lasketun lopun kellonaikaan) lisätään näytettäessä: muu
  /// kuin 0 vain, kun tiedoston kellonaikaa ei ole puhelimen vyöhykkeellä (yötesti 4.12.: näkymä näytti 4.30, kun
  /// tiedostossa oli 3.30).
  int get startClockShift {
    final s = started, c = startClock;
    if (s == null || c == null) return 0;
    return (c.$1 * 60 + c.$2 - (s.hour * 60 + s.minute) + 720) % 1440 - 720;
  }

  /// Aloituksen oikea hetki puhelimen nykyisellä vyöhykkeellä ([started] on treenin oma kellonaika).
  DateTime? get startedAt {
    final s = started, z = zone;
    if (s == null || z == null) return s;
    final (h, m) = startClock!;
    return DateTime.utc(s.year, s.month, s.day, h, m, s.second, s.millisecond).subtract(Duration(minutes: z)).toLocal();
  }

  /// Hetki [t] treenin omana kellonaikana.
  DateTime wallTime(DateTime t) {
    final z = zone;
    if (z == null) return t.toLocal();
    final u = t.toUtc().add(Duration(minutes: z));
    return DateTime(u.year, u.month, u.day, u.hour, u.minute, u.second, u.millisecond);
  }

  int? minutes; // kesto, kun treeni merkittiin valmiiksi
  int? feeling; // 1–5, ks. feelings

  /// Liikekohtainen fiilis (1–5), kysytään kun koko treeni tuntui raskaalta (1–2).
  Map<String, int> moveFeeling = {};

  /// Liikkeet, jotka olivat liian raskaita: seuraavalla kerralla ehdotetaan kevyempää.
  Set<String> tooHeavy = {};

  /// Päivän syyt (väsynyt, huonosti nukuttu …): seuraavalla kerralla ei nosteta painoja niiden takia.
  List<String> dayReasons = [];

  /// Liikkeet, jotka on merkitty valmiiksi (Merkitse liike valmiiksi).
  Set<String> doneMoves = {};

  /// Ohjelman liikkeet, jotka on poistettu tästä treenistä (pitkä painallus → Poista tästä treenistä).
  Set<String> skipMoves = {};

  /// Supersarjat ja kiertoharjoittelu: liikkeet tehdään ryhmän järjestyksessä vuorotellen, tauko kierroksen jälkeen.
  /// Tiedostossa "superset: Leuanveto + Pystypunnerrus; ...".
  List<List<String>> supersets = [];
  String? programDay; // ohjelmapäivän pysyvä nimi (esim. "Koko keho A"), vaikka otsikko olisi oma
  int session; // saman päivän treenin numero: 1 = vvvv-kk-pp.md, 2 = vvvv-kk-pp-2.md …
  String? activity; // urheilulaji tai liikunta (esim. Juoksu); null = salitreeni
  double? distanceKm;
  String? intensity; // kevyt / reipas / kova
  String? runType; // juoksun tyyppi (kevyt, palauttava, pitka, vauhti, intervallit, kisavauhti, kilpailu)
  int? seconds; // tarkka kesto sekunteina (kestävyyslajit; minutes on pyöristetty)
  int? kcal, hrAvg, hrMax; // sykemittarin tai älykellon tiedot (valinnainen)

  /// Sykevyön käyrä (5 s välein) ja tietojen lähteet: hrSource 'sykevyö' / 'kello' / 'käsin',
  /// kcalSource 'syke' (laskettu sykevyöstä) / 'kello' / 'käsin'. Tiedostossa hr_series, hr_source, kcal_source.
  HrSeries? hrSeries;
  String? hrSource, kcalSource;

  /// Sykevyön alkuperäiset tiedot, kun niitä on muutettu (ks. belt_data.dart). Tiedostossa belt_hr_avg, belt_hr_max,
  /// belt_kcal, belt_kcal_source ja belt_series; käyrä vain, jos se eroaa nykyisestä ("-" = vyöllä ei ollut käyrää).
  BeltData? belt;
  int? steps; // askeleet (kävely ja muut kävelylajit, valinnainen)

  /// Kirjoitetaanko laskettu askelpituus tiedostoon: uusiin treeneihin kyllä, vanhoihin vain jos rivi oli jo
  /// (vanhat tiedostot eivät muutu pelkästä avaamisesta ja tallentamisesta).
  bool strideLine = true;
  bool watchTime; // kesto tuli kellosta (ei sovelluksen ajastimesta)

  /// Kesto asetettu käsin (Muokkaa kestoa): ajastin ei korvaa sitä. Tiedostossa "duration: 50 min (käsin)".
  bool manualTime = false;

  /// Kesto on kiinnitetty (kellosta tai käsin): sovelluksen ajastin ei muuta sitä.
  bool get fixedTime => watchTime || manualTime;

  /// Kellon tietojen lähde, kun ne haettiin Health Connectista (esim. "Health Sync"; tyhjä = sovellusta ei tiedetä).
  String? healthSource;

  /// Sovellus, josta askeleet tulivat, kun se ei ole [healthSource]: muita kellon tietoja on korjattu käsin tai haettu
  /// toisesta sovelluksesta (yötesti 29.12.: sykkeen korjaus pudotti maton askeleet päivän luvusta). Tiedostossa
  /// steps_source, vain silloin kun se eroaa watch_source-rivistä.
  String? stepsSource;

  /// Laitteen sovellus, josta askeleet tuotiin; null tai tyhjä = puhelimen omat tai käsin kirjatut.
  String? get stepsFrom => stepsSource ?? healthSource;

  /// Kellon tietojen lähde vaihtuu (null = muutettu käsin). Askelten lähde säilyy, ellei askeleita haettu samalla
  /// ([newSteps]) tai kirjattu käsin treeniin, jossa niitä ei ollut.
  void setHealthSource(String? app, {bool newSteps = false}) {
    final old = stepsFrom;
    healthSource = app;
    stepsSource = newSteps || steps == null || (old ?? '').isEmpty || old == app ? null : old;
  }

  /// Health Connectin harjoituksen tunniste, kun liikunta lisättiin sieltä (ei näytetä uudelleen lisättäväksi).
  String? hcId;

  /// GPS-reitin korjaus poluille metreinä (3–10); 0 = pois; null = ei valittu (vanha reitti tai ei GPS:ää).
  int? snapM;

  /// Matka kirjoitettu käsin (Korjaa): reitin korjaus ei muuta sitä.
  bool distanceManual = false;

  /// Kahden käsipainon liikkeiden painot ennen yhteispainomerkintää (tiedostossa ei `dumbbells: total`): voivat olla
  /// käsipainoa kohden tai yhteispainoja. Tarkistetaan kerran (DumbbellReviewScreen); siihen asti tallennus ei
  /// merkitse tiedostoa tarkistetuksi. Uudet treenit kirjataan yhteispainona ja merkitään.
  bool dumbbellReview = false;

  bool get hasTotalDumbbells => exercises.any((e) => totalDumbbells(e.name) && e.sets.isNotEmpty);

  /// GPS-reitin tiedostonimi (.gpx samassa kansiossa kuin .md), esim. 2026-11-08-2.gpx.
  String? route;

  /// Tallentamaton reitti GPX-tekstinä: kirjoitetaan tiedostoksi, kun treeni tallennetaan (ei .md:hen).
  String? routeGpx;

  /// Varmuuskopiosta luettu alkuperäinen teksti: palautus kirjoittaa sen sellaisenaan (ei uudelleen muotoiltuna),
  /// jottei käsin kirjoitettu tai jäsentimelle tuntematon rivi katoa. Ei tallennu mihinkään muuhun.
  String? originalMd;

  Workout({
    required DateTime date,
    this.title = 'Treeni',
    this.warmup,
    List<ExerciseEntry>? exercises,
    this.notes = '',
    this.bodyweight,
    this.started,
    this.minutes,
    this.feeling,
    this.programDay,
    this.session = 1,
    this.activity,
    this.distanceKm,
    this.intensity,
    this.runType,
    this.seconds,
    this.kcal,
    this.hrAvg,
    this.hrMax,
    this.watchTime = false,
  }) : date = dateOnly(date),
       exercises = exercises ?? [];

  /// Vanha salitreeni ilman kestoa, fiilistä ja aloitusaikaa, eikä ohjelmasta: tuotu (esim. FitNotes) eikä kesken.
  /// Gievrassa kesken jääneellä treenillä on aloitusaika. Tuonnista ei jää merkintää tiedostoon.
  bool importedDone({DateTime? now}) =>
      activity == null &&
      minutes == null &&
      feeling == null &&
      started == null &&
      programDay == null &&
      warmup == null &&
      title == 'Treeni' &&
      date.isBefore(dateOnly(now ?? DateTime.now()));

  bool get isEmpty =>
      warmup == null &&
      activity == null &&
      hcId == null && // Health Connectista lisätty salitreeni: kellon tiedot riittävät
      exercises.every((e) => e.sets.isEmpty) &&
      notes.trim().isEmpty;

  /// Kesto sekunteina: tarkka aika, jos kirjattu, muuten minuutit.
  int? get durationSec => seconds ?? (minutes == null ? null : minutes! * 60);

  /// Vauhti sekunteina kilometrille (kestävyyslajit).
  double? get paceSecPerKm {
    final d = durationSec;
    if (d == null || d <= 0 || distanceKm == null || distanceKm! <= 0) return null;
    return d / distanceKm!;
  }

  /// Vauhti min/km (kestävyyslajit).
  /// Näytöllä "5:06 min/km"; tiedostoon kirjoitetaan ennallaan "5:06 /km" (vanhat tiedostot eivät muutu).
  String? get pace => paceSecPerKm == null ? null : paceText(paceSecPerKm!, activity);

  /// Keskimääräinen askelpituus metreinä: matka / askeleet (esim. GPS-kävely ja Health Connectin askeleet).
  /// Vain uskottavat arvot (0,3–2,5 m): koko päivän askeleet lyhyelle lenkille eivät kelpaa.
  double? get strideM {
    final d = distanceKm, s = steps;
    if (d == null || d < 0.1 || s == null || s < 100) return null;
    final m = d * 1000 / s;
    return m < 0.3 || m > 2.5 ? null : m;
  }

  /// Keskinopeus km/h.
  double? get speedKmh {
    final d = durationSec;
    if (d == null || d <= 0 || distanceKm == null || distanceKm! <= 0) return null;
    return distanceKm! / (d / 3600);
  }

  /// Ohjelmapäivän tunniste vertailuihin: pysyvä nimi tai otsikko (vanhat tiedostot).
  String get dayKey => programDay ?? title;

  /// Itsenäinen kopio (muokkaus ei koske tallennettua versiota ennen tallennusta).
  Workout copy() => parseWorkout(workoutToMarkdown(this));
}

// ---------------------------------------------------------------------------
// Markdown-muoto. Yksi tiedosto päivää kohden: <kansio>/<vuosi>/<vvvv-kk-pp>.md
//
// ---
// date: 2026-11-06
// title: Jalkapäivä
// warmup: Crosstrainer, 10 min
// bodyweight: 86,5
// start: 17:30
// zone: +02:00
// duration: 62 min
// feeling: 4 🙂 Hyvä
// tags: [treeni]
// ---
//
// # Jalkapäivä 2026-11-06
//
// ## Lämmittely
// - Crosstrainer: 10 min
//
// ## Takakyykky
// 1. 100 kg × 5
// 2. 125 kg × 5 RIR 1-2 🏆 ennätys
//
// ## Muistiinpanot
// vapaata tekstiä
// ---------------------------------------------------------------------------

/// "Miltä tuntui?" yhdellä napautuksella.
/// Päivän syyt raskaalle treenille (tallennetaan suomeksi, näytetään käännettynä).
// l10n: data
const dayReasonChoices = [
  'väsynyt',
  'huonosti nukuttu',
  'rankka päivä',
  'stressi',
  'sairastumassa',
  'huono ruokailu',
  'kipua',
];

// l10n: data
const feelings = [(1, '😫', 'Raskas'), (2, '😕', 'Tahmea'), (3, '😐', 'Ok'), (4, '🙂', 'Hyvä'), (5, '🤩', 'Loistava')];
(int, String, String)? feelingOf(int? v) => feelings.where((f) => f.$1 == v).firstOrNull;

const warmupHeading = 'Lämmittely';
const activityHeading = 'Liikunta';
const notesHeading = 'Muistiinpanot';

String _two(int n) => n.toString().padLeft(2, '0');
String isoDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

/// Näytön desimaalierotin: pilkku (suomi, saame) tai piste (englanti). Kieli asettaa (l10n.setUiLang).
bool decimalComma = true;

/// Tiedostoihin: aina pilkku, kielestä riippumatta. 2.5 -> "2,5", 100.0 -> "100"
String fileNum(double v) {
  // Enintään kolme desimaalia: liukulukuvirhe ei päädy tiedostoon eikä näytölle (3,3 kg − 1 → 2,2999999999999998).
  if (v.isFinite) v = (v * 1000).roundToDouble() / 1000;
  final s = v == v.truncateToDouble() ? v.toInt().toString() : v.toString();
  return s.replaceAll('.', ',');
}

/// Näytölle: 2.5 -> "2,5" (englanniksi "2.5"), 100.0 -> "100"
String fmtNum(double v) => decimalComma ? fileNum(v) : fileNum(v).replaceAll(',', '.');

/// Näytölle kiinteällä desimaalimäärällä: fmtDec(1.25, 1) -> "1,3" / "1.3".
String fmtDec(num v, int digits) {
  final s = v.toStringAsFixed(digits);
  return decimalComma ? s.replaceAll('.', ',') : s;
}

double? parseNum(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

/// Aikavyöhyke tiedostoon: 120 -> "+02:00", -210 -> "-03:30".
String zoneText(int minutes) => '${minutes < 0 ? '-' : '+'}${_two(minutes.abs() ~/ 60)}:${_two(minutes.abs() % 60)}';

/// "+02:00" -> 120; mahdoton arvo (käsin muokattu) = null.
int? parseZone(String? s) {
  final m = RegExp(r'^([+-])(\d{2}):(\d{2})$').firstMatch(s?.trim() ?? '');
  if (m == null) return null;
  final h = int.parse(m[2]!), min = int.parse(m[3]!);
  if (min > 59 || h * 60 + min > 14 * 60) return null;
  return (m[1] == '-' ? -1 : 1) * (h * 60 + min);
}

String workoutToMarkdown(Workout w) {
  // Lämmittely ja supersarjat kuuluvat salitreeniin: pelkkään liikuntaan niitä ei kirjoiteta (käyttäjän vienti 18.11.:
  // vanha versio jatkoi salipäivää aamun kävelyyn, ja kävelytiedostoon tuli salin lämmittely ja supersarja). Korjaa
  // samalla jo vahingoittuneen tiedoston seuraavassa tallennuksessa.
  final gymOnly = w.activity == null || w.exercises.isNotEmpty;
  final b = StringBuffer()
    ..writeln('---')
    ..writeln('date: ${isoDate(w.date)}')
    ..writeln('title: ${w.title}');
  if (w.programDay != null && w.programDay != w.title) b.writeln('day: ${w.programDay}');
  if (w.session > 1) b.writeln('session: ${w.session}');
  if (w.activity != null) b.writeln('activity: ${w.activity}');
  if (w.distanceKm != null) b.writeln('distance: ${fileNum(w.distanceKm!)} km');
  if (w.distanceManual && w.distanceKm != null) b.writeln('distance_source: manual');
  if (w.snapM case final s?) b.writeln('snap: ${s == 0 ? 'off' : '$s m'}');
  if (w.intensity != null) b.writeln('intensity: ${w.intensity}');
  if (gymOnly && w.warmup != null) b.writeln('warmup: ${w.warmup!.equipment}, ${w.warmup!.minutes} min');
  if (w.bodyweight != null) b.writeln('bodyweight: ${fileNum(w.bodyweight!)}');
  if (w.started != null) {
    final (h, m) = w.startClock!;
    b.writeln('start: ${_two(h)}:${_two(m)}');
    if (w.zone case final z?) b.writeln('zone: ${zoneText(z)}');
  }
  if (w.minutes != null) {
    final src = w.watchTime ? ' (kello)' : (w.manualTime ? ' (käsin)' : '');
    b.writeln('duration: ${w.minutes} min$src');
  }
  if (w.seconds != null) b.writeln('time: ${fmtDurationSec(w.seconds!)}');
  if (w.runType != null) b.writeln('run_type: ${w.runType}');
  if (w.steps != null) b.writeln('steps: ${w.steps}');
  // Laskettu tieto (matka / askeleet) luettavuuden vuoksi; luettaessa lasketaan aina uudelleen.
  if (w.strideM case final m? when w.strideLine) b.writeln('stride: ${fileNum((m * 100).round() / 100)} m');
  if (w.route != null) b.writeln('route: ${w.route}');
  if (w.kcal != null) b.writeln('kcal: ${w.kcal}');
  if (w.hrAvg != null) b.writeln('hr_avg: ${w.hrAvg}');
  if (w.hrMax != null) b.writeln('hr_max: ${w.hrMax}');
  if (w.hrSource case final s?) b.writeln('hr_source: $s');
  if (w.kcalSource case final s?) b.writeln('kcal_source: $s');
  // Käyrä yhdellä rivillä otsakkeessa: vanhemmat versiot ohittavat tuntemattoman avaimen (oma ##-osio näkyisi niille
  // liikkeenä).
  if (w.hrSeries case final s?) b.writeln('hr_series: ${s.encode()}');
  if (w.belt case final o?) {
    if (o.hrAvg != null) b.writeln('belt_hr_avg: ${o.hrAvg}');
    if (o.hrMax != null) b.writeln('belt_hr_max: ${o.hrMax}');
    if (o.kcal != null) b.writeln('belt_kcal: ${o.kcal}');
    if (o.kcalSource != null) b.writeln('belt_kcal_source: ${o.kcalSource}');
    if (!sameSeries(o.series, w.hrSeries)) b.writeln('belt_series: ${o.series?.encode() ?? '-'}');
  }
  if (w.hcId case final id?) b.writeln('hc_id: $id');
  if (w.healthSource case final src?) {
    b.writeln('watch_source: Health Connect${src.isEmpty ? '' : ' ($src)'}');
  }
  if (w.stepsSource case final src? when w.steps != null && src.isNotEmpty && src != w.healthSource) {
    b.writeln('steps_source: Health Connect ($src)');
  }
  if (w.feeling != null) b.writeln('feeling: ${w.feeling} ${feelingOf(w.feeling)!.$2} ${feelingOf(w.feeling)!.$3}');
  if (w.moveFeeling.isNotEmpty) {
    b.writeln(
      'move_feeling: ${w.moveFeeling.entries.map((e) => '${e.key}=${e.value}${w.tooHeavy.contains(e.key) ? ' liian raskas' : ''}').join('; ')}',
    );
  }
  if (w.dayReasons.isNotEmpty) b.writeln('day_feeling: ${w.dayReasons.join(', ')}');
  if (w.doneMoves.isNotEmpty) b.writeln('done: ${w.doneMoves.join('; ')}');
  // Kahden käsipainon painot yhteispainoina (tarkistettu tai uudella versiolla kirjattu), ks. Workout.dumbbellReview.
  if (w.hasTotalDumbbells && !w.dumbbellReview) b.writeln('dumbbells: total');
  if (w.skipMoves.isNotEmpty) b.writeln('skip: ${w.skipMoves.join('; ')}');
  if (gymOnly && w.supersets.isNotEmpty) b.writeln('superset: ${w.supersets.map((g) => g.join(' + ')).join('; ')}');
  b
    ..writeln('tags: [treeni]')
    ..writeln('---')
    ..writeln()
    ..writeln('# ${w.title} ${isoDate(w.date)}');
  if (w.activity != null) {
    b
      ..writeln()
      ..writeln('## $activityHeading')
      ..writeln(
        '- ${w.activity}${w.seconds != null
            ? ': ${fmtDurationSec(w.seconds!)}'
            : w.minutes == null
            ? ''
            : ': ${w.minutes} min'}'
        '${w.distanceKm == null ? '' : ', ${fileNum(w.distanceKm!)} km'}${w.paceSecPerKm == null ? '' : ', ${fmtPace(w.paceSecPerKm!)} /km'}'
        '${w.steps == null ? '' : ', ${w.steps} askelta'}'
        '${w.intensity == null ? '' : ', ${w.intensity}'}',
      );
  }
  if (gymOnly && w.warmup != null) {
    b
      ..writeln()
      ..writeln('## $warmupHeading')
      ..writeln('- ${w.warmup!.equipment}: ${w.warmup!.minutes} min');
  }
  for (final e in w.exercises) {
    if (e.sets.isEmpty) continue;
    b
      ..writeln()
      ..writeln('## ${e.name}');
    final m = measureOf(e.name);
    final f = fileWeightFactor(e.name, w.date); // vanhat kahden kuulan sarjat yhteispainona kuten ennen
    for (var i = 0; i < e.sets.length; i++) {
      final s = e.sets[i];
      if (m == Measure.reps) {
        b.write('${i + 1}. ${fileNum(s.kg * f)} kg × ${s.reps}');
      } else if (s.kg == 0) {
        b.write('${i + 1}. ${s.reps} ${m.suffix}');
      } else {
        b.write('${i + 1}. ${fileNum(s.kg * f)} kg × ${s.reps} ${m.suffix}');
      }
      if (s.rpe != null) b.write(' @${fileNum(s.rpe!)}');
      if (s.rir != null) b.write(' RIR ${rirLabels[s.rir]}');
      if (s.pr) b.write(' 🏆 ennätys');
      if (s.warmup) b.write(' (lämmittely)');
      if (s.kind != null) b.write(' (${s.kind})');
      b.writeln();
    }
  }
  if (w.notes.trim().isNotEmpty) {
    b
      ..writeln()
      ..writeln('## $notesHeading')
      // #-alkuiset rivit Markdown-escapella (\#): muuten "# x" luettiin otsikoksi ja "## x" liikkeeksi, jonka alle
      // muistiinpanon rivit tulkittiin sarjoiksi (testikierros 15.11.). Markdown-katselimessa näkyy "# x".
      ..writeln(
        w.notes.trim().split('\n').map((l) => l.trimLeft().startsWith('#') ? l.replaceFirst('#', r'\#') : l).join('\n'),
      );
  }
  return b.toString();
}

const _unitRe = r'(?:\s*(?:s|sek|sekuntia|askelta|askel|edestakaisin|m|metriä|toistoa|toisto|krt|kertaa)\b)?';
// "kg" valinnainen: käsin kirjoitettu "- 40 × 8" ohitettiin hiljaa (testikierros 16.11.).
final _setRe = RegExp(r'^(?:\d+[.)]|[-*])\s*(\d+(?:[.,]\d+)?)\s*(?:kg\s*)?[×xX*]\s*(\d+)' + _unitRe + r'(.*)$');
// Ilman painoa: "1. 45 s", "2. 20 askelta", "3. 8 toistoa" (käsin kirjoitettu kehonpainoliike)
final _bwSetRe = RegExp(
  r'^(?:\d+[.)]|[-*])\s*(\d+)\s*(?:s|sek|sekuntia|askelta|askel|edestakaisin|m|metriä|toistoa|toisto|krt|kertaa)\b(.*)$',
);
final _rpeRe = RegExp(r'@\s*(\d+(?:[.,]\d+)?)');
final _rirRe = RegExp(r'RIR\s*(3\+|1\s*[-–]\s*2|[0-9])');
final _warmupRe = RegExp(r'^[-*]\s*(.+?):\s*(\d+)\s*min');
final _trailingDate = RegExp(r'\s*\d{4}-\d{2}-\d{2}\s*$');

/// Lukee treenin Markdownista. Sietää käsin muokattuja tiedostoja: tuntemattomat rivit ohitetaan.
int? _parseRir(String rest) {
  final r = _rirRe.firstMatch(rest)?[1];
  if (r == null) return null;
  if (r.startsWith('3') || (int.tryParse(r) ?? 0) >= 3) return 3;
  if (r.startsWith('1') || r == '2') return 1;
  return 0;
}

String? _kindOf(String rest) {
  final r = rest.toLowerCase();
  if (r.contains('(pudotus)')) return dropSet;
  if (r.contains('(amrap)')) return amrapSet;
  return null;
}

Workout parseWorkout(String text, {DateTime? fallbackDate, int fallbackSession = 1}) {
  final lines = const LineSplitter().convert(text);
  final meta = <String, String>{};
  var i = 0;
  if (lines.isNotEmpty && lines[0].trim() == '---') {
    i = 1;
    while (i < lines.length && lines[i].trim() != '---') {
      final idx = lines[i].indexOf(':');
      if (idx > 0) meta[lines[i].substring(0, idx).trim()] = lines[i].substring(idx + 1).trim();
      i++;
    }
    i++;
  }
  // Mahdoton päivä (2026-13-40, 2026-02-30) ohitetaan: DateTime.parse siirtäisi sen toiseen päivään, jopa
  // tulevaisuuteen. Silloin päivä tiedoston nimestä.
  final rawDate = (meta['date'] ?? '').trim();
  final parsed = DateTime.tryParse(rawDate);
  final date = (parsed != null && rawDate.startsWith(isoDate(parsed)) ? parsed : null) ?? fallbackDate;
  if (date == null) throw FormatException(l10n.fi('Päivämäärä puuttuu'));
  // Negatiivinen tai nolla (käsin muokattu tiedosto) = arvoa ei ole.
  bool neg(String k) => RegExp(r'^\s*[-−]').hasMatch(meta[k] ?? '');
  double? pos(double? v) => v == null || v <= 0 ? null : v;
  final w = Workout(
    date: date,
    title: meta['title'] ?? 'Treeni',
    bodyweight: neg('bodyweight') ? null : pos(parseNum(meta['bodyweight'] ?? '')),
  );
  final st = RegExp(r'^(\d{1,2})[:.](\d{2})').firstMatch(meta['start'] ?? '');
  if (st != null && int.parse(st[1]!) < 24 && int.parse(st[2]!) < 60) {
    final h = int.parse(st[1]!), m = int.parse(st[2]!);
    w
      ..setStartClock(h, m)
      ..zone = parseZone(meta['zone']);
  }
  w.session = int.tryParse(meta['session'] ?? '') ?? fallbackSession;
  final act = meta['activity']?.trim();
  if (act != null && act.isNotEmpty) w.activity = act;
  w.distanceKm = neg('distance')
      ? null
      : pos(parseNum(RegExp(r'[\d.,]+').firstMatch(meta['distance'] ?? '')?[0] ?? ''));
  final inten = meta['intensity']?.trim();
  if (inten != null && inten.isNotEmpty) w.intensity = inten;
  int? num(String k) => neg(k) ? null : int.tryParse(RegExp(r'\d+').firstMatch(meta[k] ?? '')?[0] ?? '');
  w.kcal = num('kcal');
  w.steps = num('steps');
  // Vanha tiedosto, jossa matka ja askeleet jo ovat: ei muuteta. Askeleet myöhemmin (esim. Health Connect): kirjoitetaan.
  w.strideLine = meta.containsKey('stride') || w.strideM == null;
  // Reitti: vain tiedostonimi samasta kansiosta (ei polkuja).
  final route = meta['route']?.trim();
  if (route != null && RegExp(r'^[\w.-]+\.gpx$').hasMatch(route)) w.route = route;
  if (w.steps == 0) w.steps = null;
  w.hrAvg = num('hr_avg');
  w.hrMax = num('hr_max');
  const sources = {'sykevyö', 'kello', 'käsin', 'syke', 'nopeus'};
  if (meta['hr_source']?.trim() case final s? when sources.contains(s)) w.hrSource = s;
  if (meta['kcal_source']?.trim() case final s? when sources.contains(s)) w.kcalSource = s;
  if (meta['hr_series'] case final s?) w.hrSeries = HrSeries.decode(s, w.date);
  if (meta.keys.any((k) => k.startsWith('belt_'))) {
    final ks = meta['belt_kcal_source']?.trim();
    w.belt = BeltData(
      hrAvg: num('belt_hr_avg'),
      hrMax: num('belt_hr_max'),
      kcal: num('belt_kcal'),
      kcalSource: sources.contains(ks) ? ks : null,
      series: meta['belt_series'] == null ? w.hrSeries : HrSeries.decode(meta['belt_series']!, w.date),
    );
  }
  w.watchTime = (meta['duration'] ?? '').contains('kello');
  w.manualTime = !w.watchTime && (meta['duration'] ?? '').contains('käsin');
  final source = RegExp(r'^Health Connect(?: \((.*)\))?$');
  final src = source.firstMatch(meta['watch_source']?.trim() ?? '');
  if (src != null) w.healthSource = src[1] ?? '';
  final stepsSrc = source.firstMatch(meta['steps_source']?.trim() ?? '')?[1];
  if (w.steps != null && (stepsSrc ?? '').isNotEmpty && stepsSrc != w.healthSource) w.stepsSource = stepsSrc;
  final hc = meta['hc_id']?.trim();
  if (hc != null && RegExp(r'^[\w.:-]{1,100}$').hasMatch(hc)) w.hcId = hc;
  final day = meta['day']?.trim();
  if (day != null && day.isNotEmpty) w.programDay = day;
  w.feeling = int.tryParse(RegExp(r'^\d').firstMatch(meta['feeling'] ?? '')?[0] ?? '');
  if (feelingOf(w.feeling) == null) w.feeling = null;
  for (final part in (meta['move_feeling'] ?? '').split(';')) {
    final m = RegExp(r'^\s*(.+?)=([1-5])(\s+liian raskas)?\s*$').firstMatch(part);
    if (m == null) continue;
    w.moveFeeling[m[1]!] = int.parse(m[2]!);
    if (m[3] != null) w.tooHeavy.add(m[1]!);
  }
  w.dayReasons = [
    for (final r in (meta['day_feeling'] ?? '').split(','))
      if (r.trim().isNotEmpty) r.trim(),
  ];
  w.doneMoves = {
    for (final r in (meta['done'] ?? '').split(';'))
      if (r.trim().isNotEmpty) exerciseRenames[r.trim()] ?? r.trim(),
  };
  w.skipMoves = {
    for (final r in (meta['skip'] ?? '').split(';'))
      if (r.trim().isNotEmpty) exerciseRenames[r.trim()] ?? r.trim(),
  };
  w.supersets = [
    for (final g in (meta['superset'] ?? '').split(';'))
      if ([
            for (final x in g.split(' + '))
              if (x.trim().isNotEmpty) exerciseRenames[x.trim()] ?? x.trim(),
          ]
          case final names when names.toSet().length >= 2)
        names.toSet().toList(),
  ];
  w.minutes = num('duration');
  w.seconds = parseDurationSec(meta['time'] ?? '');
  final rt = meta['run_type']?.trim();
  if (rt != null && rt.isNotEmpty) w.runType = rt;
  w.distanceManual = meta['distance_source']?.trim() == 'manual';
  final snap = meta['snap']?.trim();
  if (snap == 'off') {
    w.snapM = 0;
  } else if (int.tryParse(RegExp(r'^(\d+)').firstMatch(snap ?? '')?[1] ?? '') case final m?) {
    w.snapM = m.clamp(3, 10);
  }

  String? section;
  final notes = <String>[];
  for (; i < lines.length; i++) {
    final line = lines[i];
    final t = line.trim();
    if (t.startsWith('## ')) {
      section = t.substring(3).trim();
      section = exerciseRenames[section] ?? section;
      if (section != warmupHeading && section != notesHeading && section != activityHeading) {
        w.exercises.add(ExerciseEntry(section));
      }
      continue;
    }
    if (t.startsWith('# ')) {
      if (!meta.containsKey('title')) {
        final title = t.substring(2).replaceAll(_trailingDate, '').trim();
        if (title.isNotEmpty) w.title = title;
      }
      continue;
    }
    if (section == null) continue;
    if (section == warmupHeading) {
      final m = _warmupRe.firstMatch(t);
      if (m != null) w.warmup = Warmup(m[1]!, int.parse(m[2]!));
    } else if (section == notesHeading) {
      notes.add(t.startsWith(r'\#') ? line.replaceFirst(r'\#', '#') : line);
    } else {
      // Liikunta-osion alla ei ole liikettä: sarjalta näyttävä rivi (käsin lisätty "- 400 m veto") ohitetaan.
      // Ennen se kaatoi koko tiedoston luvun tai meni edellisen liikkeen sarjaksi.
      if (section == activityHeading || w.exercises.isEmpty) continue;
      final m = _setRe.firstMatch(t);
      final bw = m == null ? _bwSetRe.firstMatch(t) : null;
      if (bw != null) {
        w.exercises.last.sets.add(
          SetEntry(
            0,
            int.parse(bw[1]!),
            pr: (bw[2] ?? '').contains('🏆'),
            rir: _parseRir(bw[2] ?? ''),
            warmup: (bw[2] ?? '').contains('lämmittely'),
            kind: _kindOf(bw[2] ?? ''),
          ),
        );
        continue;
      }
      if (m != null) {
        final rest = m[3] ?? '';
        final rpe = _rpeRe.firstMatch(rest);
        final rir = _rirRe.firstMatch(rest)?[1];
        w.exercises.last.sets.add(
          SetEntry(
            parseNum(m[1]!)!,
            int.parse(m[2]!),
            rpe: rpe == null ? null : parseNum(rpe[1]!),
            pr: rest.contains('🏆'),
            warmup: rest.contains('lämmittely'),
            kind: _kindOf(rest),
            rir: rir == null
                ? null
                : rir.startsWith('3') || (int.tryParse(rir) ?? 0) >= 3
                ? 3
                : rir.startsWith('1') || rir == '2'
                ? 1
                : 0,
          ),
        );
      }
    }
  }
  w.notes = notes.join('\n').trim();
  if (w.notes == '-') w.notes = '';
  w.dumbbellReview = w.hasTotalDumbbells && meta['dumbbells'] != 'total';
  // Vanhat kahden kuulan sarjat yhteispainosta kuulaa kohden (ks. fileWeightFactor).
  for (final e in w.exercises) {
    final f = fileWeightFactor(e.name, w.date);
    if (f != 1) {
      for (final s in e.sets) {
        s.kg = s.kg / f;
      }
    }
  }
  return w;
}

/// Päivä muodossa vvvv-kk-pp vain, jos se on olemassa: DateTime.parse hyväksyy mahdottoman päivän (2026-13-45) ja
/// siirtää sen eteenpäin (14.2.2027), jolloin tiedostonimestä luettu treeni päätyi tulevaisuuteen (testi 17.11.).
DateTime? strictDate(String s) {
  final d = DateTime.tryParse(s);
  return d != null && s.startsWith(isoDate(d)) ? d : null;
}
