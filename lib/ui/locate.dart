import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../gps_recorder.dart';
import '../l10n.dart';

/// Testeille: kansio sovelluksen oman kansion tilalle.
Directory? lastLocationDir;

/// Viimeisin sijainti tiedostossa laite/sijainti.txt. Kansio laite/ on rajattu Androidin varmuuskopion ja laitteesta
/// toiseen siirron ulkopuolelle (backup_rules.xml, data_extraction_rules.xml): sijainti ei lähde tästä puhelimesta.
/// Ennen 0.7.9.3 se oli SharedPreferencesissä, joka varmuuskopioidaan (yötesti 27.12.).
Future<File> _locationFile() async =>
    File(p.join((lastLocationDir ?? await getApplicationSupportDirectory()).path, 'laite', 'sijainti.txt'));

void _writeLocation(File f, double lat, double lon) {
  f.parent.createSync(recursive: true);
  f.writeAsStringSync('$lat\n$lon\n', flush: true);
}

/// Viimeisin tunnettu sijainti (tallennuksesta tai sijainnin hausta) karttojen ehdotusta varten. Vain puhelimeen.
/// Siirtää samalla vanhan tallennuspaikan sijainnin (kutsutaan myös käynnistyksessä).
Future<(double, double)?> lastLocation() async {
  final sp = await SharedPreferences.getInstance();
  final lat = sp.getDouble('map_last_lat'), lon = sp.getDouble('map_last_lon');
  final old = lat == null || lon == null ? null : (lat, lon);
  try {
    final f = await _locationFile();
    // Uudempi tieto on aina tiedostossa; vanha poistetaan vasta, kun tiedosto on varmasti olemassa.
    if (!f.existsSync() && old != null) _writeLocation(f, old.$1, old.$2);
    if (!f.existsSync()) return old;
    if (lat != null) await sp.remove('map_last_lat');
    if (lon != null) await sp.remove('map_last_lon');
    final v = f.readAsLinesSync().map(double.tryParse).toList();
    if (v.length < 2 || v[0] == null || v[1] == null) return old;
    return (v[0]!, v[1]!);
  } catch (_) {
    return old;
  }
}

Future<void> saveLastLocation(double lat, double lon) async {
  try {
    _writeLocation(await _locationFile(), lat, lon);
    final sp = await SharedPreferences.getInstance();
    await sp.remove('map_last_lat');
    await sp.remove('map_last_lon');
  } catch (_) {
    // Ei tallennusta: kartta kysyy sijainnin seuraavalla kerralla uudelleen.
  }
}

/// Sijainti kerran, ei tallennusta: puhelimen jo tietämä, muuten GPS (enintään minuutti). Null: ei lupaa, ei löytynyt tai [cancel] päättyi.
/// [area]: riittää tieto kunnasta, joten kelpaa vuorokauden vanha ja karkea sijainti (GPS ei usein toimi sisällä).
/// [denied] ja [notFound] näytetään ilmoituksena; [quiet]: ei kysytä lupaa eikä ilmoiteta mitään.
Future<(double, double)?> locateOnce(
  BuildContext context, {
  required String purpose,
  required String denied,
  required String notFound,
  required Future<void> cancel,
  bool quiet = false,
  bool area = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  var closed = false;
  unawaited(cancel.then((_) => closed = true));
  final st = quiet ? await Permission.locationWhenInUse.status : await Permission.locationWhenInUse.request();
  if (closed) return null;
  if (!st.isGranted) {
    // Lupa evätty (toisella kerralla pysyvästi: Android ei enää kysy): ei hiljaista umpikujaa (yötesti 16.11.).
    if (!quiet) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(denied),
          action: st.isPermanentlyDenied
              ? SnackBarAction(label: t('Avaa sovelluksen luvat'), onPressed: openAppSettings)
              : null,
          persist: false,
        ),
      );
    }
    return null;
  }
  try {
    final f = area
        ? await AndroidGpsSource().lastKnown(const Duration(hours: 24), 3000)
        : await AndroidGpsSource().lastKnown(const Duration(minutes: 10), 200);
    if (closed) return null;
    if (f != null) {
      await saveLastLocation(f.lat, f.lon);
      return (f.lat, f.lon);
    }
  } catch (_) {
    // Ei saatavilla: haetaan GPS:llä.
  }
  // Puhelimen sijainti pois päältä: kerrotaan heti, eikä odoteta turhaan minuuttia (Nothing, 26.12.).
  try {
    if (!await AndroidGpsSource().enabled()) {
      if (!closed && !quiet) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(t('Sijainti on pois päältä puhelimen asetuksista.')),
            action: SnackBarAction(
              label: t('Avaa sijaintiasetukset'),
              onPressed: () => AndroidGpsSource().openSettings(),
            ),
            persist: false,
          ),
        );
      }
      return null;
    }
  } catch (_) {
    // Ei tiedossa: yritetään GPS:llä.
  }
  // Edellisen haun lopetus ensin: muuten sen stop() pysäyttäisi tämän juuri käynnistämän paikannuksen.
  final end = Completer<void>(), before = GpsRecorder.locating;
  GpsRecorder.locating = end.future;
  try {
    await before;
    if (closed) return null;
    final loc = await _locate(purpose, cancel);
    if (loc != null) {
      await saveLastLocation(loc.$1, loc.$2);
    } else if (!closed && !quiet) {
      messenger.showSnackBar(SnackBar(content: Text(notFound)));
    }
    return loc;
  } finally {
    end.complete();
    if (GpsRecorder.locating == end.future) GpsRecorder.locating = null;
  }
}

Future<(double, double)?> _locate(String purpose, Future<void> cancel) async {
  final src = AndroidGpsSource();
  // Kesken jäänyt tai käynnissä oleva reitin tallennus: käytetään sen paikannuksia, eikä palvelua pysäytetä
  // tai tallennettuja paikannuksia poisteta.
  Future<bool> recording() async => GpsRecorder.inUse || await GpsRecorder.pendingSport() != null;
  final bool foreign;
  try {
    foreign = await recording() || await src.running();
  } catch (_) {
    return null;
  }
  final done = Completer<(double, double)?>();
  final sub = src.events.listen((e) {
    final f = fixFromEvent(e);
    if (f != null && f.accuracy <= 100 && !done.isCompleted) done.complete((f.lat, f.lon));
  }, onError: (_) {});
  unawaited(
    cancel.then((_) {
      if (!done.isCompleted) done.complete(null);
    }),
  );
  try {
    if (!foreign) await src.start(title: t('Haetaan sijaintia'), text: purpose, channel: t('Reitin tallennus'));
    return await done.future.timeout(const Duration(seconds: 60), onTimeout: () => null);
  } finally {
    await sub.cancel();
    // Treenin tallennus on voinut alkaa haun aikana: silloin paikannus on jo sen käytössä.
    if (!foreign && !await recording()) {
      await src.stop();
      await src.clearSaved();
    }
  }
}
