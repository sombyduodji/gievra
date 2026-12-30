import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treenipaivakirja/theme.dart';
import 'package:treenipaivakirja/ui/landscape.dart';

/// Salitreenin punainen maisema lasketaan väri kerrallaan (LandscapePainter.tinted) eikä ColorFilterillä, joka vaatisi
/// oman piirtokerroksen. Lopputuloksen pitää näyttää samalta.
void main() {
  for (final dark in [false, true]) {
    testWidgets('Sävytetty maisema on sama kuin BlendMode.color -suodattimella, ${dark ? 'tumma' : 'vaalea'}', (
      t,
    ) async {
      await t.runAsync(() async {
        final tint = Color.lerp(Sami.red, const Color(0xFFB9A8A6), dark ? .72 : .62)!;
        const s = Size(390, 110);
        Future<List<int>> pixels({required bool filter}) async {
          final r = ui.PictureRecorder();
          final c = Canvas(r);
          if (filter) c.saveLayer(Offset.zero & s, Paint()..colorFilter = ColorFilter.mode(tint, BlendMode.color));
          LandscapePainter(dark, bell: false, low: true, tint: filter ? null : tint).paint(c, s);
          if (filter) c.restore();
          final i = await r.endRecording().toImage(390, 110);
          return (await i.toByteData())!.buffer.asUint8List();
        }

        final a = await pixels(filter: true), b = await pixels(filter: false);
        // Tasaiset pinnat samat; vain reunojen pehmennys ja liukuvärin väliarvot saavat poiketa hieman.
        var sum = 0, off = 0;
        for (var i = 0; i < a.length; i++) {
          final d = (a[i] - b[i]).abs();
          sum += d;
          if (d > 10) off++;
        }
        expect(sum / a.length, lessThan(2), reason: 'keskimääräinen ero / 255');
        expect(off / a.length, lessThan(.01), reason: 'selvästi eri kuvapisteiden osuus');
      });
    });
  }
}
