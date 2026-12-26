import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// FitNotes-tuonnin väliaikainen kopio (terveystietoja). Poistetaan tuonnin lopuksi; ks. [removeImportLeftovers].
const fitnotesImportTmp = 'fitnotes-import.db';

/// FitNotes-viennin väliaikainen tiedosto ennen tallennusdialogia.
const fitnotesExportTmp = 'FitNotes_Backup.fitnotes';

/// Jos sovellus suljettiin kesken tuonnin esikatselun tai viennin, väliaikainen kopio terveystiedoista jäi
/// välimuistiin seuraavaan tuontiin asti (yötesti 17.12.). Poistetaan ne käynnistyksessä, ennen kuin
/// "Avaa sovelluksella" -tiedosto ehtii aloittaa uuden tuonnin. Samalla yli tunnin vanhat jaetut ja lähetetyt kopiot
/// (yötesti 18.12.); tuoreet jäävät, koska vastaanottava sovellus voi vielä lukea niitä.
Future<void> removeImportLeftovers() async {
  if (kIsWeb) return;
  try {
    await removeImportLeftoversIn((await getTemporaryDirectory()).path);
  } catch (e) {
    debugPrint('Väliaikaistiedostojen siivous: $e');
  }
}

/// Välimuistin juuressa olevat Gievran omat jakokopiot: treenin .md (2026-11-03.md, 2026-11-03-2.md),
/// automaattisen varmuuskopion zip ja varmistetun tallennuksen kopio (tallennus-…).
final _sharedCopy = RegExp(r'^(\d{4}-\d{2}-\d{2}(-\d+)?\.md|gievra-automaattinen-.*\.zip|tallennus-.+)$');

/// Kansiot, joissa on vain Gievran jakamia, lähettämiä tai avaamia kopioita (treenikuvat, ongelmaraportin liitteet).
/// share_plus/: share_plus kopioi jokaisen jaetun tiedoston sinne, ja vastaanottaja lukee juuri sen kopion; laajennus
/// tyhjentää kansion vasta seuraavan jaon alussa, joten viimeksi jaettu treeni tai koko varmuuskopio jäi välimuistiin
/// (yötesti 19.12.). opened/: "Avaa sovelluksella" -tiedostojen kopiot (MainActivity.kt siivoaa vasta seuraavalla
/// avauksella). file_picker/: tiedostonvalitsin kopioi jokaisen valitun tiedoston (varmuuskopio-zip, FitNotes,
/// karttapaketti, ongelmaraportin liite) sinne eikä poista niitä koskaan (yötesti 19.12.); tuonti tyhjentää kansion
/// lopuksi ([clearPickedFiles]), tämä siivoaa kaatumisen tai keskeytyksen jäljiltä.
const _sharedDirs = ['share', 'reports', 'unreadable', 'share_plus', 'opened', 'file_picker'];

/// Kuinka moni tuonti tai näkymä käyttää vielä valitsimen kopioita ([holdPickedFiles]).
int _pickedHolders = 0;

/// Testeille: valitsimen kopioita käyttävien määrä.
int get pickedFileHolders => _pickedHolders;

/// Valitsimen kopioita käytetään: [clearPickedFiles] ei poista niitä ennen kuin jokainen pitäjä on päästänyt irti.
/// Kansio on yhteinen kaikille valinnoille, joten toisen tuonnin siivous poisti kesken olevan tuonnin tiedoston
/// (yötesti 20.12.: karttapaketin tuonti odottaa käyttäjän vastausta, ja välissä "Avaa sovelluksella" -tuonti;
/// samoin vikailmoituksen valitut liitteet ennen lähetystä).
void holdPickedFiles() => _pickedHolders++;

/// Vapauttaa [holdPickedFiles]-varauksen ja poistaa kopiot, kun kukaan ei enää käytä niitä.
Future<void> releasePickedFiles() async {
  if (_pickedHolders > 0) _pickedHolders--;
  await clearPickedFiles();
}

/// Tiedostonvalitsimen kopiot pois heti tuonnin päätyttyä (myös peruttaessa tai virheen jälkeen): ne ovat koko
/// varmuuskopion tai FitNotes-tietokannan kopioita terveystietoineen (yötesti 19.12.). Vain Androidilla ja iOS:llä
/// valitsin tekee kopioita. Ei tee mitään, jos jokin muu vielä käyttää niitä ([holdPickedFiles]).
Future<void> clearPickedFiles() async {
  if (_pickedHolders > 0) return;
  if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
  try {
    await FilePicker.clearTemporaryFiles();
  } catch (e) {
    debugPrint('Valitsimen kopioiden poisto: $e');
  }
}

/// Testeille: siivous annetusta kansiosta. SQLiten sivutiedostot (-journal, -wal, -shm) mukana.
Future<void> removeImportLeftoversIn(String dir, {DateTime? now}) async {
  for (final name in [
    fitnotesImportTmp,
    '$fitnotesImportTmp-journal',
    '$fitnotesImportTmp-wal',
    '$fitnotesImportTmp-shm',
    fitnotesExportTmp,
  ]) {
    final f = File(p.join(dir, name));
    if (await f.exists()) await f.delete();
  }
  final limit = (now ?? DateTime.now()).subtract(const Duration(hours: 1));
  Future<void> deleteIfOld(FileSystemEntity e) async {
    try {
      if ((await e.stat()).modified.isBefore(limit)) await e.delete(recursive: true);
    } catch (_) {}
  }

  final root = Directory(dir);
  if (!await root.exists()) return;
  await for (final e in root.list(followLinks: false)) {
    if (e is File && _sharedCopy.hasMatch(p.basename(e.path))) await deleteIfOld(e);
  }
  for (final name in _sharedDirs) {
    final d = Directory(p.join(dir, name));
    if (!await d.exists()) continue;
    await for (final e in d.list(followLinks: false)) {
      await deleteIfOld(e);
    }
  }
}
