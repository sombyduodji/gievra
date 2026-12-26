import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:treenipaivakirja/temp_cleanup.dart';

void main() {
  test(
    'Keskeytyneen FitNotes-tuonnin ja -viennin väliaikaistiedostot poistetaan, muut jäävät (yötesti 17.12.)',
    () async {
      final dir = await Directory.systemTemp.createTemp('gievra-siivous');
      addTearDown(() => dir.delete(recursive: true));
      final gone = [
        fitnotesImportTmp,
        '$fitnotesImportTmp-journal',
        '$fitnotesImportTmp-wal',
        '$fitnotesImportTmp-shm',
        fitnotesExportTmp,
      ];
      for (final n in [...gone, 'muu.txt']) {
        File(p.join(dir.path, n)).writeAsStringSync('keksitty');
      }
      Directory(p.join(dir.path, 'share')).createSync();
      await removeImportLeftoversIn(dir.path);
      for (final n in gone) {
        expect(File(p.join(dir.path, n)).existsSync(), isFalse, reason: n);
      }
      expect(File(p.join(dir.path, 'muu.txt')).existsSync(), isTrue);
      expect(Directory(p.join(dir.path, 'share')).existsSync(), isTrue);
      // Tyhjä kansio: ei virhettä.
      await removeImportLeftoversIn(dir.path);
    },
  );

  test('Yli tunnin vanhat jakokopiot poistetaan käynnistyksessä, tuoreet ja muut jäävät (yötesti 18.12.)', () async {
    final dir = await Directory.systemTemp.createTemp('gievra-jaot');
    addTearDown(() => dir.delete(recursive: true));
    final now = DateTime(2026, 12, 18, 12);
    final old = now.subtract(const Duration(hours: 2));
    final fresh = now.subtract(const Duration(minutes: 10));
    File touch(String rel, DateTime t) {
      final f = File(p.join(dir.path, rel))..createSync(recursive: true);
      f.writeAsStringSync('keksitty');
      f.setLastModifiedSync(t);
      return f;
    }

    // Kansion muokkausaika (Dartissa ei setLastModifiedSync-vastinetta kansioille).
    Directory touchDir(Directory d, DateTime t) {
      Process.runSync('touch', ['-d', t.toIso8601String(), d.path]);
      return d;
    }

    final gone = <FileSystemEntity>[
      touch('2026-11-03.md', old),
      touch('2026-11-03-2.md', old),
      touch('gievra-automaattinen-2026-12-01-ennen-0.7.7.zip', old),
      touch('tallennus-treenit.zip', old),
      touch('share/kuva.png', old),
      touch('reports/liite.txt', old),
      touch('unreadable/rikki.fit', old),
      touch('share_plus/2026-11-03.md', old), // share_plusin oma kopio, jonka vastaanottaja luki (yötesti 19.12.)
      touch('share_plus/gievra-automaattinen-2026-12-01-0705-ennen-0.7.7.zip', old),
      touch('opened/file-123', old),
      // Tiedostonvalitsimen kopio valitusta varmuuskopiosta omassa uuid-kansiossaan (yötesti 19.12.).
      touchDir(touch('file_picker/0f1e-vanha/varmuuskopio.zip', old).parent, old),
    ];
    final kept = <FileSystemEntity>[
      touch('2026-11-04.md', fresh), // juuri jaettu: vastaanottaja voi vielä lukea
      touch('share/uusi.png', fresh),
      touch('reports/uusi.txt', fresh),
      touch('share_plus/2026-11-04.md', fresh), // vastaanottaja voi vielä lukea
      touch('opened/file-456', fresh),
      touchDir(touch('file_picker/9a8b-uusi/varmuuskopio.zip', fresh).parent, fresh), // tuonti voi olla kesken
      touch('muistiinpano.md', old), // ei Gievran jakokopio
    ];
    await removeImportLeftoversIn(dir.path, now: now);
    for (final f in gone) {
      expect(f.existsSync(), isFalse, reason: f.path);
    }
    for (final f in kept) {
      expect(f.existsSync(), isTrue, reason: f.path);
    }
  });

  test('valitsimen kopiot: siivous odottaa, kunnes kaikki käyttäjät ovat päästäneet irti', () async {
    expect(pickedFileHolders, 0);
    holdPickedFiles(); // esim. karttapaketin tuonti odottaa vastausta
    holdPickedFiles(); // välissä "Avaa sovelluksella" -tuonti
    await releasePickedFiles(); // jälkimmäinen valmis: ei vielä siivousta
    expect(pickedFileHolders, 1);
    await releasePickedFiles();
    expect(pickedFileHolders, 0);
    await releasePickedFiles(); // ylimääräinen vapautus ei vie lukua alle nollan
    expect(pickedFileHolders, 0);
  });
}
