import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'belt_data.dart';
import 'hr_calc.dart';
import 'l10n.dart';
import 'models.dart';
import 'sleep.dart' show NightMetrics, SleepSession;
import 'sports.dart';

// Health Connect (Android): treenin jälkeen syke, kalorit ja askeleet kellosta. Ei tuoda kaikkea historiaa: haetaan vain
// tämän treenin aikaväliä lähellä olevat harjoitukset, ja käyttäjä vahvistaa ("Onko tämä se?"). Tiedot luetaan
// laitteella (ks. android/.../HealthBridge.kt), eikä mitään lähetetä verkkoon.

/// Health Connectista löytynyt ehdokas: kellon harjoitus tai pelkkä sykedata treenin ajalta.
class HealthCandidate {
  final bool session; // false = sykedata ilman harjoitusta (treenin omalta ajalta)
  final DateTime start, end;
  final String? title;
  final int? type;
  final String app;
  final int? hrAvg, hrMax, kcal, steps;

  /// Health Connectin tunniste (tehdyn liikunnan lisäys) ja matka metreinä (jos luettu).
  final String? id;
  final double? meters;

  /// Askeleet ilman harjoitusta (yhtenäinen kävely, jota mikään sovellus ei tallentanut harjoitukseksi) ja sen
  /// tallentanut sovellus (paketti).
  final bool stepsOnly;
  final String? pkg;

  /// Askeleet sovelluksittain (vianetsintä, näkyy Onko tämä se? -ikkunassa pienellä).
  final String? stepsInfo;

  /// Harjoituksen tallentaneen sovelluksen omat askeleet ja kaikkien sovellusten askeleet samalta ajalta
  /// (samaa minuuttia ei lasketa kahdesti). Kävelyyn ja retkeilyyn käyttäjä valitsee, kumpi lisätään.
  final int? ownSteps, allSteps;

  /// Sykelukemat (aika, lyönnit) käyräksi: kellon tai sormuksen syke treenin aikana (ennen vain keskiarvo ja maksimi).
  final List<(DateTime, int)> hrSamples;
  const HealthCandidate({
    required this.session,
    required this.start,
    required this.end,
    this.title,
    this.type,
    this.app = '',
    this.hrAvg,
    this.hrMax,
    this.kcal,
    this.steps,
    this.id,
    this.meters,
    this.stepsOnly = false,
    this.pkg,
    this.stepsInfo,
    this.ownSteps,
    this.allSteps,
    this.hrSamples = const [],
  });

  static List<(DateTime, int)> samplesOf(Map m) {
    final ts = (m['hrT'] as List?) ?? const [], vs = (m['hrV'] as List?) ?? const [];
    return [
      for (var i = 0; i < ts.length && i < vs.length; i++)
        (DateTime.fromMillisecondsSinceEpoch((ts[i] as num).toInt()), (vs[i] as num).toInt()),
    ];
  }

  /// Askelista tehty liikunta saman ajan sykkeellä, kaloreilla ja matkalla (rangeStats).
  HealthCandidate withStats(Map m) => HealthCandidate(
    session: session,
    start: start,
    end: end,
    title: title,
    type: type,
    app: app,
    hrAvg: (m['hrAvg'] as num?)?.toInt(),
    hrMax: (m['hrMax'] as num?)?.toInt(),
    kcal: (m['kcal'] as num?)?.toInt(),
    steps: steps,
    id: id,
    meters: (m['meters'] as num?)?.toDouble(),
    stepsOnly: stepsOnly,
    pkg: pkg,
    hrSamples: samplesOf(m),
  );

  /// Puhelimen oma askelmittari: Android merkitsee sen tunnisteella eikä sovelluksen nimellä.
  static String appName(String? raw) => (raw ?? '').replaceAll('@phone', t('Puhelimen askelmittari'));

  /// Askeleet lähteittäin vianetsintään, käyttöliittymän kielellä: "Oura: 5200, minuuteittain paras: 5300, Health
  /// Connect yhteensä: 5400". Natiivipuoli antaa vain luvut.
  static String? stepsInfoText(Map m) {
    final src = (m['stepsBySource'] as String?)?.trim() ?? '';
    final best = (m['stepsMinuteBest'] as num?)?.toInt();
    final total = (m['stepsHcTotal'] as num?)?.toInt();
    final parts = [
      if (src.isNotEmpty) appName(src),
      if (best != null) t('minuuteittain paras: {0}', [best]),
      if (total != null) t('Health Connect yhteensä: {0}', [total]),
    ];
    return parts.isEmpty ? null : parts.join(', ');
  }

  factory HealthCandidate.fromMap(Map m) => HealthCandidate(
    session: m['kind'] == 'session',
    start: DateTime.fromMillisecondsSinceEpoch((m['start'] as num).toInt()),
    end: DateTime.fromMillisecondsSinceEpoch((m['end'] as num).toInt()),
    title: (m['title'] as String?)?.trim().isEmpty ?? true ? null : (m['title'] as String).trim(),
    type: (m['type'] as num?)?.toInt(),
    app: appName(m['app'] as String?),
    hrAvg: (m['hrAvg'] as num?)?.toInt(),
    hrMax: (m['hrMax'] as num?)?.toInt(),
    kcal: (m['kcal'] as num?)?.toInt(),
    steps: (m['steps'] as num?)?.toInt(),
    id: m['id'] as String?,
    meters: (m['meters'] as num?)?.toDouble(),
    stepsInfo: stepsInfoText(m),
    ownSteps: (m['ownSteps'] as num?)?.toInt(),
    allSteps: (m['allSteps'] as num?)?.toInt(),
    hrSamples: samplesOf(m),
    pkg: m['pkg'] as String?,
  );

  /// Joukkotuonnin listan harjoitus (sessionList) Health Connectin tiedoilla (rangeStats) samassa muodossa kuin
  /// päivän harjoitukset (sessions).
  Map<String, Object?> toListMap() => {
    'kind': session ? 'session' : 'steps',
    'id': id,
    'start': start.millisecondsSinceEpoch,
    'end': end.millisecondsSinceEpoch,
    'title': title,
    'type': type,
    'app': app,
    'pkg': pkg,
  };

  /// Treenin oma aika ilman harjoitusta ja ilman sykettä: pelkät askeleet.
  bool get stepsWindow => !session && hrAvg == null && hrMax == null;

  Duration get duration => end.difference(start);
  bool get hasData => hrAvg != null || hrMax != null || kcal != null || (steps ?? 0) > 0;
}

/// Lajit, joihin askeleet voi hakea treenin ajalta ilman harjoitusta ja joissa valitaan sovelluksen omat
/// tai kaikkien lähteiden askeleet (käyttäjän valinta: kävely ja retkeily).
const stepChoiceSports = {'Kävely', 'Retkeily'};
bool stepChoiceSport(String? activity) => stepChoiceSports.contains(activity);

/// Askelvaihtoehdot ehdokkaasta: (sovelluksen nimi tai null = kaikki lähteet, askeleet). Sama luku vain kerran.
List<(String?, int)> stepOptions(HealthCandidate c) {
  final own = c.ownSteps ?? 0, all = c.allSteps ?? c.steps ?? 0;
  return [
    if (c.session && own > 0 && c.app.isNotEmpty) (c.app, own),
    if (all > 0 && !(c.session && own == all && c.app.isNotEmpty)) (null, all),
  ];
}

/// Treenin aikaväli: alku ja kesto treenistä; ilman alkuaikaa koko päivä (kesto vain vertailuun).
(DateTime, DateTime, bool) workoutWindow(Workout w) {
  final secs = w.seconds ?? (w.minutes == null ? null : w.minutes! * 60);
  if (w.started != null) {
    final s = w.startedAt!;
    return (s, s.add(Duration(seconds: secs ?? 3600)), true);
  }
  final day = DateTime(w.date.year, w.date.month, w.date.day);
  return (day, addDays(day, 1), false); // kesäaikasiirtymän päivä on 23 tai 25 h
}

/// Ehdokkaat parhaasta huonoimpaan: päällekkäisyys treenin kanssa (osuus pidemmästä), muuten alkuaikojen ero.
/// Mukana vain "riittävän lähellä" olevat: aikavälit menevät päällekkäin tai alkavat enintään 45 min erossa.
/// Ilman alkuaikaa (koko päivä) verrataan kestoon. Pelkkä sykedata tulee kellon harjoitusten jälkeen.
/// [others]: muut tallennetut treenit. Lähellä oleva, mutta ei päällekkäinen harjoitus jätetään pois, jos se menee
/// päällekkäin jonkin toisen treenin kanssa: se kuuluu sille (salitreeni ja heti perään kävely kotiin: kävelylle
/// tarjottiin salitreenin kellon tietoja, kuvakierros 20.11.).
List<HealthCandidate> rankCandidates(Workout w, List<HealthCandidate> all, {List<Workout> others = const []}) {
  final (start, end, timed) = workoutWindow(w);
  bool otherOwns(HealthCandidate c) => others.any((o) {
    if (identical(o, w) || o.started == null || o.started == w.started) return false;
    final (os, oe, _) = workoutWindow(o);
    return c.start.isBefore(oe) && c.end.isAfter(os);
  });
  final dur = timed ? end.difference(start) : Duration(seconds: w.seconds ?? (w.minutes ?? 60) * 60);
  double score(HealthCandidate c) {
    if (!c.hasData) return double.negativeInfinity;
    final bonus = c.session ? 0.0 : -0.5;
    if (!timed) {
      if (c.start.isBefore(start) || !c.start.isBefore(end)) return double.negativeInfinity;
      final diff = (c.duration - dur).inSeconds.abs();
      return 1 - diff / 7200 + bonus;
    }
    final overlap = (c.end.isBefore(end) ? c.end : end).difference(c.start.isAfter(start) ? c.start : start);
    if (overlap.inSeconds > 0) {
      final longer = c.duration > dur ? c.duration : dur;
      return 1 + overlap.inSeconds / (longer.inSeconds == 0 ? 1 : longer.inSeconds) + bonus;
    }
    if (otherOwns(c)) return double.negativeInfinity;
    final gap = c.start.difference(start).inSeconds.abs();
    return gap <= 45 * 60 ? 1 - gap / 2700 + bonus : double.negativeInfinity;
  }

  final scored = [for (final c in all) (c, score(c))].where((e) => e.$2 > double.negativeInfinity).toList()
    ..sort((a, b) => b.$2.compareTo(a.$2));
  return [for (final e in scored) e.$1];
}

/// Korvaisiko Health Connectin harjoitus sykevyön tai käsin kirjatut sykkeet tai kalorit (kysytään ensin).
bool protectedHr(Workout w, HealthCandidate c) =>
    ((c.hrAvg != null || c.hrMax != null) && (w.hrSource == 'sykevyö' || w.hrSource == 'käsin')) ||
    (c.kcal != null && (w.kcalSource == 'syke' || w.kcalSource == 'käsin'));

/// Täyttää treeniin syke- ja kaloritiedot ehdokkaasta (vain ne, jotka löytyivät); askeleet vain lajeihin, joissa
/// ne kirjataan (kävely, juoksu, retkeily …).
/// [replace]: korvataanko sykevyön tai käsin kirjatut sykkeet ja kalorit (käyttäjä vahvisti, ks. [protectedHr]).
void applyCandidate(Workout w, HealthCandidate c, {bool steps = false, int? chosenSteps, bool replace = false}) {
  final keepHr = !replace && (w.hrSource == 'sykevyö' || w.hrSource == 'käsin');
  final keepKcal = !replace && (w.kcalSource == 'syke' || w.kcalSource == 'käsin');
  if (!keepHr && (c.hrAvg != null || c.hrMax != null)) {
    keepBelt(w);
    // Kellon syke korvaa vyön tai aiemman kellon käyrän: käyrä kellon lukemista (käyttäjä 15.11.: Oura näyttää
    // käyrän, Gievra vain keskisykkeen), muuten pois, ettei käyrä ja alueet näytä eri lukuja kuin keskisyke ja maksimi.
    final series = hrSeriesFor(w, c.hrSamples);
    if (series != null) {
      w.hrSeries = series;
    } else if (w.hrSource == 'sykevyö' || w.hrSource == 'kello') {
      w.hrSeries = null;
    }
    if (c.hrAvg != null) w.hrAvg = c.hrAvg;
    if (c.hrMax != null) w.hrMax = c.hrMax;
    w.hrSource = 'kello';
  }
  if (!keepKcal && c.kcal != null) {
    keepBelt(w);
    w.kcal = c.kcal;
    w.kcalSource = 'kello';
  }
  final n = chosenSteps ?? c.steps;
  final newSteps = steps && (n ?? 0) > 0;
  if (newSteps) w.steps = n;
  // Health Connectista lisätty liikunta (sama harjoitus): myös matka päivittyy, ellei sitä ole kirjoitettu käsin.
  // Ei salitreeniin (testikierros 21.11.: tuotu salitreeni sai kellon matkan).
  if (w.activity != null && w.hcId != null && w.hcId == c.id && (c.meters ?? 0) > 0 && !w.distanceManual) {
    w.distanceKm = (c.meters! / 10).round() / 100;
  }
  w.setHealthSource(c.app, newSteps: newSteps);
}

/// Sykekäyrä treeniin [w]: alku treenin omana kellonaikana (käyrä tallennetaan kellonaikana kuten treenin alku).
HrSeries? hrSeriesFor(Workout w, List<(DateTime, int)> samples) {
  final s = hrSeriesFromHealth(samples);
  return s == null ? null : HrSeries(w.wallTime(s.start), s.interval, s.values);
}

/// Health Connectin sykelukemista käyrä. Väli lähteen tiheyden mukaan (lukemien välien mediaani: Oura / Health Sync
/// 5 s, harvempi kello 30–60 s), ettei harva kello näytä katkoilta. Alle 2 lukemaa: ei käyrää.
HrSeries? hrSeriesFromHealth(List<(DateTime, int)> samples) {
  final xs = [
    for (final s in samples)
      if (s.$2 > 0) s,
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  if (xs.length < 2) return null;
  final gaps = [for (var i = 1; i < xs.length; i++) xs[i].$1.difference(xs[i - 1].$1).inMilliseconds / 1000]..sort();
  final median = gaps[gaps.length ~/ 2];
  final interval = const [5, 10, 15, 30, 60].firstWhere((v) => median <= v, orElse: () => 60);
  final t0 = xs.first.$1;
  final start = DateTime(t0.year, t0.month, t0.day, t0.hour, t0.minute, t0.second);
  return HrSeries.fromSamples(xs, interval: interval, start: start, end: xs.last.$1.add(const Duration(seconds: 1)));
}

/// Kanava Android-puolelle (HealthBridge.kt).
class HealthConnect {
  static const _ch = MethodChannel('fi.somby.gievra/health');

  /// available, update (Health Connect -sovellus asennettava tai päivitettävä) tai unavailable.
  static Future<String> status() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return 'unavailable';
    try {
      return await _ch.invokeMethod<String>('status') ?? 'unavailable';
    } catch (_) {
      return 'unavailable';
    }
  }

  /// [import]: tehdyn liikunnan lisäys tarvitsee lisäksi matkan lukuluvan.
  /// [sleep]: Uni-kortti (unijaksot ja syke); [sleep] + [history]: vanhempi unihistoria.
  /// [heartRate]: Palautuminen-kortti (vain sykkeen luku).
  /// Liikunnan tuonti ja kellon tiedot: vain harjoitukset ovat pakollisia; [all] = myös syke, kalorit, askeleet (ja matka).
  static Future<bool> granted({
    bool import = false,
    bool steps = false,
    bool history = false,
    bool sleep = false,
    bool metrics = false,
    bool heartRate = false,
    bool all = false,
  }) async =>
      await _ch.invokeMethod<bool>('granted', {
        'all': all,
        'heartRate': heartRate,
        'import': import,
        'steps': steps,
        'history': history,
        'sleep': sleep,
        'metrics': metrics,
      }) ??
      false;

  /// Tukeeko Health Connect vanhemman historian lukua (yli 30 päivää ennen luvan antamista).
  static Future<bool> historyAvailable() async {
    try {
      return await _ch.invokeMethod<bool>('historyAvailable') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Lupakysely; [write] vain kehitysversiossa (testitiedot emulaattorille).
  static Future<bool> request({
    bool write = false,
    bool import = false,
    bool steps = false,
    bool history = false,
    bool sleep = false,
    bool metrics = false,
    bool heartRate = false,
  }) async =>
      await _ch.invokeMethod<bool>('request', {
        'heartRate': heartRate,
        'write': write,
        'import': import,
        'steps': steps,
        'history': history,
        'sleep': sleep,
        'metrics': metrics,
      }) ??
      false;

  /// Yöarvot öittäin (Yöarvot-kortti): [windows] = päivä -> (alku, loppu).
  /// [apps] = päivä -> unen lähteen sovellus: sen yön arvot vain siitä sovelluksesta (käyttäjä 20.11.).
  static Future<Map<DateTime, NightMetrics>> nightMetrics(
    Map<DateTime, (DateTime, DateTime)> windows, {
    Map<DateTime, String> apps = const {},
  }) async {
    final r = await _ch.invokeMethod<List>('nightMetrics', {
      'windows': [
        for (final e in windows.entries)
          [isoDate(e.key), e.value.$1.millisecondsSinceEpoch, e.value.$2.millisecondsSinceEpoch, apps[e.key] ?? ''],
      ],
    });
    final out = <DateTime, NightMetrics>{};
    for (final m in (r ?? const []).cast<Map>()) {
      double? d(String k) => (m[k] as num?)?.toDouble();
      final n = NightMetrics(
        hrv: d('hrv'),
        spo2: d('spo2'),
        spo2Min: d('spo2Min'),
        rr: d('rr'),
        temp: d('temp'),
        rest: d('rest'),
      );
      if (!n.isEmpty) out[DateTime.parse(m['day'] as String)] = n;
    }
    return out;
  }

  /// Unijaksot aikaväliltä [start]–[end] (Uni-kortti; lähteen valinta lib/sleep.dart).
  static Future<List<SleepSession>> sleepSessions(DateTime start, DateTime end) async {
    final r = await _ch.invokeMethod<List>('sleepSessions', {
      'start': start.millisecondsSinceEpoch,
      'end': end.millisecondsSinceEpoch,
    });
    return [
      for (final m in (r ?? const []).cast<Map>())
        SleepSession(
          DateTime.fromMillisecondsSinceEpoch((m['start'] as num).toInt()),
          DateTime.fromMillisecondsSinceEpoch((m['end'] as num).toInt()),
          awake: Duration(milliseconds: (m['awakeMs'] as num? ?? 0).toInt()),
          // Toisen sovelluksen kirjaamat vaiheet: vain järkevät arvot (0–24 h), muu ohitetaan (yötesti 24.11.).
          stageMs: {
            for (final e in ((m['stageMs'] as Map?) ?? const {}).entries)
              if (e.value case final num v when v > 0 && v <= 24 * 3600 * 1000)
                int.tryParse('${e.key}') ?? 0: v.toInt(),
          },
          app: HealthCandidate.appName(m['app'] as String?),
          lowHr: (m['lowHr'] as num?)?.toInt(),
        ),
    ];
  }

  /// Päivän [day] harjoitukset (alkavat sinä päivänä, laitteen aikavyöhykkeellä) tunnisteineen ja matkoineen.
  static Future<List<HealthCandidate>> sessions(DateTime day) async {
    final start = DateTime(day.year, day.month, day.day);
    final r = await _ch.invokeMethod<List>('sessions', {
      'start': start.millisecondsSinceEpoch,
      'end': DateTime(day.year, day.month, day.day + 1).millisecondsSinceEpoch,
    });
    return [for (final m in r ?? const []) HealthCandidate.fromMap(m as Map)];
  }

  /// Päivän askeltietueet (askelista tehty liikunta).
  static Future<List<StepRecord>> stepRecords(DateTime day) async {
    final r = await _ch.invokeMethod<List>('stepRecords', {
      'start': DateTime(day.year, day.month, day.day).millisecondsSinceEpoch,
      'end': DateTime(day.year, day.month, day.day + 1).millisecondsSinceEpoch,
    });
    return [for (final m in r ?? const []) StepRecord.fromMap(m as Map)];
  }

  /// Joukkotuonti: kaikki harjoitukset välillä [from, to) ilman sykettä ja muita tietoja (ks. [fullSession]).
  static Future<List<HealthCandidate>> sessionList(DateTime from, DateTime to) async {
    final r = await _ch.invokeMethod<List>('sessionList', {
      'start': from.millisecondsSinceEpoch,
      'end': to.millisecondsSinceEpoch,
    });
    return [for (final m in r ?? const []) HealthCandidate.fromMap(m as Map)];
  }

  /// Joukkotuonti: listan harjoitus syke-, kalori-, askel- ja matkatietoineen tallentaneelta sovellukselta.
  static Future<HealthCandidate> fullSession(HealthCandidate c) async {
    final m = await _ch.invokeMethod<Map>('rangeStats', {
      'start': c.start.millisecondsSinceEpoch,
      'end': c.end.millisecondsSinceEpoch,
      'pkg': c.pkg,
    });
    return HealthCandidate.fromMap({...?m, ...c.toListMap()});
  }

  /// Aikavälin syke, kalorit ja matka sovellukselta [pkg].
  static Future<HealthCandidate> withRangeStats(HealthCandidate c) async {
    final m = await _ch.invokeMethod<Map>('rangeStats', {
      'start': c.start.millisecondsSinceEpoch,
      'end': c.end.millisecondsSinceEpoch,
      'pkg': c.pkg,
    });
    return m == null ? c : c.withStats(m);
  }

  static Future<List<HealthCandidate>> candidates(DateTime start, DateTime end) async {
    final r = await _ch.invokeMethod<List>('candidates', {
      'start': start.millisecondsSinceEpoch,
      'end': end.millisecondsSinceEpoch,
    });
    return [for (final m in r ?? const []) HealthCandidate.fromMap(m as Map)];
  }

  /// Päivän askeleet päivittäin (Health Connectin koonti ilman päällekkäisyyksiä): päivä -> (askeleet, sovellukset).
  static Future<Map<DateTime, (int, List<String>)>> dailySteps(DateTime from, DateTime to) async {
    final r = await _ch.invokeMethod<List>('dailySteps', {'from': isoDate(from), 'to': isoDate(to)});
    return {
      for (final m in (r ?? const []).cast<Map>())
        DateTime.parse(m['date'] as String): (
          (m['steps'] as num).toInt(),
          [for (final a in (m['apps'] as List? ?? const [])) HealthCandidate.appName(a as String?)],
        ),
    };
  }

  /// Laitteen sovelluksen [label] liikunta päivänä [day] ajalla [start]..[end]: (päivän koonnin jo sisältämät
  /// sovelluksen askeleet, muiden sovellusten askeleet liikunnan ajalta). Null, jos sovellusta ei löydy.
  static Future<(int, int)?> deviceSteps(DateTime day, DateTime start, DateTime end, String label) async {
    final m = await _ch.invokeMethod<Map>('deviceSteps', {
      'date': isoDate(day),
      'start': start.millisecondsSinceEpoch,
      'end': end.millisecondsSinceEpoch,
      'label': label,
    });
    final inc = (m?['included'] as num?)?.toInt() ?? -1;
    if (inc < 0) return null;
    return (inc, (m?['others'] as num?)?.toInt() ?? 0);
  }

  /// Aikavälin askeleet Health Connectin koonnista (ilman päällekkäisyyksiä).
  static Future<int> stepsInRange(DateTime start, DateTime end) async =>
      ((await _ch.invokeMethod<num>('stepsInRange', {
                'start': start.millisecondsSinceEpoch,
                'end': end.millisecondsSinceEpoch,
              })) ??
              0)
          .toInt();

  /// Yhden päivän askeleet sovelluksittain (vertailuun): sovellus -> askeleet.
  static Future<Map<String, int>> dayStepsByApp(DateTime day) async {
    final r = await _ch.invokeMethod<List>('dayStepsByApp', {'date': isoDate(day)});
    return {
      for (final m in (r ?? const []).cast<Map>())
        HealthCandidate.appName(m['app'] as String?): (m['steps'] as num).toInt(),
    };
  }

  /// Yön alin syke aamuittain [from]..[to] (etusivun palautumiskortti); sykkeen lukulupa riittää.
  /// [app]: vain tämän sovelluksen syke (valittu unen lähde), muuten kaikki lähteet.
  static Future<Map<DateTime, int>> nightLowHr(DateTime from, DateTime to, {String? app}) async {
    final r = await _ch.invokeMethod<List>('nightLowHr', {'from': isoDate(from), 'to': isoDate(to), 'app': app});
    return {for (final e in (r ?? const []).cast<List>()) DateTime.parse(e[0] as String): (e[1] as num).toInt()};
  }

  static Future<void> openSettings() => _ch.invokeMethod('settings');

  /// Kehitysversio: keksitty harjoitus sykkeineen emulaattorille.
  static Future<void> debugInsert(DateTime start, DateTime end, {int type = 56, int bpm = 145}) => _ch.invokeMethod(
    'debugInsert',
    {'start': start.millisecondsSinceEpoch, 'end': end.millisecondsSinceEpoch, 'type': type, 'bpm': bpm},
  );
}

// ---- Tehdyn liikunnan lisäys Health Connectista (asetus, oletus pois) ----

/// Health Connectin harjoitustyyppi (ExerciseSessionRecord.EXERCISE_TYPE_*) Gievran lajiksi; null = ei tunneta
/// (käyttäjä valitsee). Salitreenit eivät ole liikuntaa: ks. [isStrengthType].
String? sportForHealthType(int? type) => switch (type) {
  56 || 57 => 'Juoksu', // juoksu, juoksumatto
  79 => 'Kävely',
  37 => 'Retkeily',
  8 || 9 => 'Pyöräily', // myös kuntopyörä
  73 || 74 => 'Uinti',
  61 => 'Hiihto',
  62 => 'Laskettelu',
  53 || 54 => 'Soutu',
  46 => 'Melonta',
  39 || 60 => 'Luistelu',
  63 => 'Lumikenkäily',
  64 => 'Jalkapallo',
  5 => 'Koripallo',
  78 => 'Lentopallo',
  38 => 'Jääkiekko',
  66 => 'Squash',
  2 => 'Sulkapallo',
  76 => 'Tennis',
  75 => 'Pöytätennis',
  32 => 'Golf',
  26 => 'Ryhmäliikunta',
  83 => 'Jooga',
  48 => 'Pilates',
  16 => 'Tanssi',
  51 => 'Kiipeily',
  44 || 11 => 'Kamppailulajit',
  71 => 'Liikkuvuus ja venyttely',
  _ => null,
};

/// Voimaharjoittelu (Health Connect): kirjataan Gievran salitreeniin, ei liikunnaksi.
bool isStrengthType(int? type) => type == 70 || type == 81 || type == 13;

/// Päivän harjoitukset, joita ei vielä ole Gievrassa, ja jo lisättyjen määrä. Jo lisätty = sama Health Connectin
/// tunniste (hc_id) tai Gievran liikunta, joka on suurimmaksi osaksi samaan aikaan (yli puolet lyhyemmästä).
(List<HealthCandidate>, int) newHealthSessions(List<HealthCandidate> all, List<Workout> existing) {
  final ids = {for (final w in existing) ?w.hcId};
  bool overlaps(HealthCandidate c, Workout w) {
    if (w.activity == null || w.started == null) return false;
    final secs = w.seconds ?? (w.minutes ?? 0) * 60;
    if (secs <= 0) return false;
    final ws = w.startedAt!, we = ws.add(Duration(seconds: secs));
    final o = (c.end.isBefore(we) ? c.end : we).difference(c.start.isAfter(ws) ? c.start : ws).inSeconds;
    final shorter = c.duration.inSeconds < secs ? c.duration.inSeconds : secs;
    return o > 0 && shorter > 0 && o * 2 > shorter;
  }

  // Salitreeni on jo lisätty, jos samaan aikaan olevaan salitreeniin on jo haettu kellon tiedot.
  bool gymHasIt(HealthCandidate c, Workout w) {
    if (w.activity != null || w.healthSource == null || w.started == null) return false;
    final we = w.startedAt!.add(Duration(seconds: w.durationSec ?? 0));
    return w.startedAt!.isBefore(c.end) && we.isAfter(c.start);
  }

  final fresh = <HealthCandidate>[];
  var done = 0;
  for (final c in all) {
    final strength = isStrengthType(c.type);
    if ((c.id != null && ids.contains(c.id)) || existing.any((w) => strength ? gymHasIt(c, w) : overlaps(c, w))) {
      done++;
    } else {
      fresh.add(c);
    }
  }
  return (fresh, done);
}

/// Uusi liikunta harjoituksesta [c] lajille [sport]: alku, tarkka kesto, matka, syke, kalorit ja askeleet.
Workout workoutFromHealth(HealthCandidate c, String sport, {required int session}) {
  final sp = sportOf(sport);
  // Enintään vuorokausi: virheellinen merkintä toisessa sovelluksessa ei saa tehdä viikkojen mittaista liikuntaa.
  final secs = c.duration.inSeconds.clamp(0, 24 * 3600);
  final km = (c.meters ?? 0) > 0 && (sp?.distance ?? false) ? (c.meters! / 10).round() / 100 : null;
  final w = Workout(
    date: DateTime(c.start.year, c.start.month, c.start.day),
    title: sport,
    activity: sport,
    session: session,
    seconds: secs,
    minutes: minutesFromSeconds(secs),
    distanceKm: km,
    kcal: c.kcal,
    hrAvg: c.hrAvg,
    hrMax: c.hrMax,
    watchTime: true,
  );
  w.setStart(c.start);
  if ((sp?.steps ?? false) && (c.steps ?? 0) > 0) w.steps = c.steps;
  w.healthSource = c.app;
  w.hcId = c.id;
  return w;
}

/// Salitreeni Health Connectista: kellon tiedot (aloitus, kesto, syke, kalorit) päivän salitreeniin, jos sellainen on
/// (lähimpänä samaa aikaa oleva, johon ei vielä ole liitetty harjoitusta), muuten uusi salitreeni ilman liikkeitä.
/// Palauttaa (treeni, uusi?). Ei tallenna.
(Workout, bool) gymFromHealth(HealthCandidate c, List<Workout> sameDay, {required int nextSession}) {
  final gyms = [
    for (final w in sameDay)
      if (w.activity == null && w.hcId == null) w,
  ];
  int dist(Workout w) => w.started == null ? 1 << 30 : w.startedAt!.difference(c.start).inMinutes.abs();
  gyms.sort((a, b) => dist(a).compareTo(dist(b)));
  final found = gyms.isEmpty ? null : gyms.first.copy();
  final w =
      found ??
      Workout(
        date: DateTime(c.start.year, c.start.month, c.start.day),
        title: 'Treeni', // tiedostoon suomeksi kuten muutkin
        session: nextSession,
      );
  w.setStart(c.start);
  w.minutes = (c.duration.inSeconds / 60).round().clamp(1, 600);
  // Kellon tarkka kesto sekunteina (yhteenvedot pyöristävät minuuteiksi).
  w.seconds = c.duration.inSeconds.clamp(1, 600 * 60);
  w.watchTime = true;
  w.hcId = c.id ?? 'hc-${c.start.millisecondsSinceEpoch}';
  applyCandidate(w, c);
  return (w, found == null);
}

/// Health Connectin askeltietue (stepRecords).
class StepRecord {
  final DateTime start, end;
  final int count;
  final String pkg, app;
  const StepRecord(this.start, this.end, this.count, {this.pkg = '', this.app = ''});
  factory StepRecord.fromMap(Map m) => StepRecord(
    DateTime.fromMillisecondsSinceEpoch((m['start'] as num).toInt()),
    DateTime.fromMillisecondsSinceEpoch((m['end'] as num).toInt()),
    (m['count'] as num).toInt(),
    pkg: m['pkg'] as String? ?? '',
    app: HealthCandidate.appName(m['app'] as String?),
  );
}

int _overlapSec(DateTime a0, DateTime a1, DateTime b0, DateTime b1) {
  final s = a0.isAfter(b0) ? a0 : b0;
  final e = a1.isBefore(b1) ? a1 : b1;
  final d = e.difference(s).inSeconds;
  return d > 0 ? d : 0;
}

/// Yhtenäiset kävelyt askeltietueista, joille ei ole harjoitusta: vähintään [minLen] askelia tahdilla vähintään
/// [minCadence] askelta minuutissa, katkot enintään [gap]. Saman sovelluksen päällekkäiset tietueet lasketaan kerran;
/// jos kaksi sovellusta laski saman kävelyn (esim. puhelin ja kävelymatto), mukaan otetaan se, jolla on enemmän
/// askelia. Pois jäävät kävelyt, jotka ovat suurimmaksi osaksi jonkin Health Connectin harjoituksen aikana [sessions].
List<HealthCandidate> stepStretches(
  List<StepRecord> records, {
  List<HealthCandidate> sessions = const [],
  int minCadence = 60,
  Duration gap = const Duration(minutes: 2),
  Duration minLen = const Duration(minutes: 10),
}) {
  final byPkg = <String, List<StepRecord>>{};
  for (final r in records) {
    final secs = r.end.difference(r.start).inSeconds;
    if (secs <= 0 || r.count <= 0) continue;
    if (r.count * 60 / secs < minCadence) continue; // päivän summa tai hidas tallustelu
    (byPkg[r.pkg] ??= []).add(r);
  }
  final found = <(DateTime, DateTime, int, StepRecord)>[];
  for (final rs in byPkg.values) {
    // Alun mukaan; samasta hetkestä alkavista pisin ensin (koko kävelyn summa ennen minuuttitietueita).
    rs.sort((a, b) {
      final c = a.start.compareTo(b.start);
      return c != 0 ? c : b.end.compareTo(a.end);
    });
    DateTime? s, e;
    var n = 0.0;
    late StepRecord first;
    void close() {
      final a = s, b = e;
      if (a != null && b != null && b.difference(a) >= minLen) found.add((a, b, n.round(), first));
    }

    for (final r in rs) {
      final cur = e;
      if (s == null || cur == null || r.start.isAfter(cur.add(gap))) {
        close();
        s = r.start;
        e = r.end;
        n = r.count.toDouble();
        first = r;
        continue;
      }
      if (!r.end.isAfter(cur)) continue; // kokonaan jo laskettu
      final len = r.end.difference(r.start).inMilliseconds;
      final fresh = r.end.difference(r.start.isAfter(cur) ? r.start : cur).inMilliseconds;
      n += r.count * fresh / len;
      e = r.end;
    }
    close();
  }
  found.sort((a, b) => b.$3.compareTo(a.$3)); // eniten askelia ensin
  final kept = <(DateTime, DateTime, int, StepRecord)>[];
  for (final f in found) {
    final len = f.$2.difference(f.$1).inSeconds;
    bool mostly(DateTime a, DateTime b) {
      final shorter = [len, b.difference(a).inSeconds].reduce((x, y) => x < y ? x : y);
      return _overlapSec(f.$1, f.$2, a, b) * 2 > shorter;
    }

    if (kept.any((k) => mostly(k.$1, k.$2))) continue;
    if (sessions.any((c) => c.session && mostly(c.start, c.end))) continue;
    kept.add(f);
  }
  kept.sort((a, b) => a.$1.compareTo(b.$1));
  return [
    for (final (st, en, n, r) in kept)
      HealthCandidate(
        session: false,
        stepsOnly: true,
        start: st,
        end: en,
        app: r.app,
        pkg: r.pkg,
        steps: n,
        id: 'steps:${st.millisecondsSinceEpoch}',
      ),
  ];
}
