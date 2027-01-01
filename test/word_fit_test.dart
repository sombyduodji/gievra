import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treenipaivakirja/ui/widgets.dart';

// Pisin sana ei katkea kapeassakaan tilassa; mahtuva teksti ei muutu (1.1.2027).
void main() {
  Future<RenderParagraph> show(WidgetTester tester, String text, double width, {bool dialog = false}) async {
    Widget w = SizedBox(
      width: width,
      child: WordFit(text, style: const TextStyle(fontSize: 20)),
    );
    if (dialog) {
      w = AlertDialog(
        content: IntrinsicWidth(child: IntrinsicHeight(child: w)),
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Center(child: Material(child: w)),
      ),
    );
    expect(tester.takeException(), isNull);
    return tester.renderObject<RenderParagraph>(find.text(text));
  }

  Set<double> tops(RenderParagraph p, String text, String word) {
    final i = text.indexOf(word);
    return {for (final b in p.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + word.length))) b.top};
  }

  const text = 'Vuoiŋŋasteami áigemihttár dál';
  for (final dialog in [false, true]) {
    testWidgets('pitkä sana pysyy yhdellä rivillä (ikkunassa: $dialog)', (tester) async {
      final p = await show(tester, text, 120, dialog: dialog);
      for (final w in text.split(' ')) {
        expect(tops(p, text, w), hasLength(1), reason: w);
      }
      if (!dialog) expect(tester.getSize(find.byType(WordFit)).width, lessThanOrEqualTo(120));
    });
  }

  testWidgets('mahtuva teksti ennallaan ja napautus osuu', (tester) async {
    await show(tester, text, 700);
    final fit = tester.getSize(find.byType(LongestWordFit));
    expect(fit.height, tester.getSize(find.text(text)).height);
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 100,
            child: LongestWordFit(
              child: GestureDetector(
                onTap: () => taps++,
                child: const Text(text, style: TextStyle(fontSize: 20)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(LongestWordFit));
    expect(taps, 1);
  });
}
