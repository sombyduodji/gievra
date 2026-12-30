import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treenipaivakirja/ui/widgets.dart';

/// Kuten Android 14+ tekstikoolla 2,0: pieni teksti kaksinkertaistuu, isompi suurenee vähemmän.
class _Nonlinear extends TextScaler {
  const _Nonlinear();
  @override
  double scale(double fontSize) => fontSize <= 8 ? fontSize * 2 : 16 + (fontSize - 8) * .8;
  @override
  double get textScaleFactor => 2;
}

void main() {
  testWidgets('Pitkä sana mahtuu riville myös Androidin epälineaarisella tekstin suurennuksella', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: _Nonlinear()),
          child: Center(
            child: SizedBox(
              width: 100,
              child: WordFitText('Molemmatkin', width: 100, style: TextStyle(fontSize: 26, height: 1)),
            ),
          ),
        ),
      ),
    );
    final style = t.widget<Text>(find.text('Molemmatkin')).style!;
    final p = TextPainter(
      text: TextSpan(text: 'Molemmatkin', style: style),
      textDirection: TextDirection.ltr,
      textScaler: const _Nonlinear(),
    )..layout();
    expect(p.width, lessThanOrEqualTo(100));
    p.dispose();
  });
}
