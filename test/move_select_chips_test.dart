import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/ui/move_select.dart';

// Aloituksen liikevalinta: kategorianapin teksti mahtuu nappiin myös isolla tekstikoolla (yötesti 3.12.2026).
void main() {
  for (final scale in [1.0, 1.3, 2.0, 2.3]) {
    testWidgets('Kategorianapin teksti napin sisällä ($scale)', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(700, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, c) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: c!,
          ),
          home: const MoveSelectScreen(),
        ),
      );
      await tester.pump();
      final chip = find.byType(ChoiceChip).first;
      final text = tester.getRect(find.descendant(of: chip, matching: find.byType(Text)).first);
      final box = tester.getRect(chip);
      expect(text.top, greaterThanOrEqualTo(box.top));
      expect(text.bottom, lessThanOrEqualTo(box.bottom));
    });
  }
}
