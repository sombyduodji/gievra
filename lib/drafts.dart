import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'models.dart';

// Keskeneräinen liikuntakirjaus (lomake, ajanotto, GPS-reitti ennen Tallenna-painiketta) talteen muutaman sekunnin
// välein, jotta se ei katoa, jos Android sulkee sovelluksen muistin vähyyden vuoksi. Tiedosto on sovelluksen
// omassa kansiossa (ei treenikansiossa: luonnos ei ole vielä treeni). Poistetaan tallennettaessa tai kun
// kirjauksesta poistutaan itse.

class ActivityDraft {
  /// Testejä varten: luonnoksen kansio.
  @visibleForTesting
  static Directory? dirOverride;

  /// Yli vuorokauden vanha luonnos ei palaudu enää.
  static const maxAge = Duration(hours: 24);

  static Future<File> _file() async =>
      File(p.join((dirOverride ?? await getApplicationSupportDirectory()).path, 'liikunta-luonnos.json'));

  static String? _last;

  /// Tallennusten järjestys: [_done] = viimeisin valmis tai poistettu. Sitä vanhempi, myöhässä valmistuva tallennus ei
  /// korvaa uudempaa luonnosta eikä tuo poistettua takaisin.
  static int _seq = 0;
  static int _done = 0;

  /// Väliaikaistiedostot kierrossa, jotta päällekkäiset tallennukset eivät sekoitu eikä kesken jääneitä kerry.
  static const _tmpFiles = 8;
  static File _tmp(File f, int n) => File('${f.path}.tmp${n % _tmpFiles}');

  /// Testejä varten: montako kertaa luonnosta on yritetty tallentaa.
  @visibleForTesting
  static int debugSaves = 0;

  /// Tallentaa luonnoksen, jos se on muuttunut. [extra]: näkymän oma tila (ajanotto, reitti …).
  static Future<void> save(Workout w, {Map<String, Object?> extra = const {}}) async {
    debugSaves++;
    if (kIsWeb) return;
    final text = jsonEncode({
      'saved': DateTime.now().toUtc().toIso8601String(),
      'md': workoutToMarkdown(w),
      'session': w.session,
      'extra': extra,
    });
    // Aika muuttuu joka kerta: verrataan ilman sitä.
    final key = jsonEncode([workoutToMarkdown(w), w.session, extra]);
    if (key == _last) return;
    final n = ++_seq;
    try {
      // Ensin väliaikaiseen tiedostoon: jos sovellus suljetaan kesken kirjoituksen, edellinen luonnos jää ehjäksi.
      final f = await _file();
      final tmp = _tmp(f, n);
      await tmp.writeAsString(text, flush: true);
      if (n < _done) {
        if (tmp.existsSync()) tmp.deleteSync();
        return;
      }
      tmp.renameSync(f.path); // heti tarkistuksen perään, ettei poisto ehdi väliin
      _done = n;
      _last = key;
    } catch (_) {}
  }

  /// Palautettava luonnos: treeni ja näkymän oma tila; null, jos ei ole tai se on vanhentunut.
  static Future<(Workout, Map<String, Object?>)?> load() async {
    if (kIsWeb) return null;
    try {
      final f = await _file();
      if (!await f.exists()) return null;
      final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final saved = DateTime.tryParse(m['saved'] as String? ?? '');
      if (saved == null || DateTime.now().difference(saved) > maxAge) {
        await clear();
        return null;
      }
      final w = parseWorkout(m['md'] as String, fallbackSession: m['session'] as int? ?? 1);
      if (w.activity == null) return null;
      return (w, Map<String, Object?>.from(m['extra'] as Map? ?? const {}));
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    _last = null;
    _done = ++_seq;
    if (kIsWeb) return;
    try {
      final f = await _file();
      if (await f.exists()) await f.delete();
      for (var i = 0; i < _tmpFiles; i++) {
        if (await _tmp(f, i).exists()) await _tmp(f, i).delete();
      }
    } catch (_) {}
  }
}
