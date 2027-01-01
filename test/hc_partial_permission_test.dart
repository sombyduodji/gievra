import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/ui/health_import.dart';

// Health Connect -tuonti osalla luvista (käyttäjä 1.1.2027): vain harjoitukset ovat pakollisia, kielletyt tiedot
// jäävät tyhjiksi ja siitä kerrotaan.
const _ch = MethodChannel('fi.somby.gievra/health');

void main() {
  var required = true, all = false;
  final opened = <String>[];
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    required = true;
    all = false;
    opened.clear();
    store.workouts = [];
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_ch, (call) async {
      opened.add(call.method);
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day, 0, 1);
      return switch (call.method) {
        'status' => 'available',
        'granted' => (call.arguments as Map)['all'] == true ? all : required,
        // Syke, kalorit, askeleet ja matka puuttuvat: luku ilman lupia.
        'sessions' => [
          {
            'kind': 'session',
            'id': 'x1',
            'start': start.millisecondsSinceEpoch,
            'end': start.add(const Duration(minutes: 30)).millisecondsSinceEpoch,
            'title': 'Testikävely',
            'type': 79,
            'app': 'Testikello',
            'hrCount': 0,
            'hrT': <int>[],
            'hrV': <int>[],
            'stepsBySource': '',
          },
        ],
        'stepRecords' => throw PlatformException(code: 'health', message: 'SecurityException'),
        _ => null,
      };
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_ch, null));

  Future<void> show(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: HealthImportScreen()));
    await tester.pumpAndSettle();
  }

  final note = find.byKey(const ValueKey('hcPartial'));

  testWidgets('vain harjoitukset sallittu: liikunta näkyy, ja puuttuvista kerrotaan', (tester) async {
    await show(tester);
    expect(find.text('Anna lupa'), findsNothing);
    expect(find.textContaining('Testikello'), findsOneWidget);
    expect(find.textContaining('❤️'), findsNothing);
    expect(note, findsOneWidget);
    await tester.tap(find.text('Avaa Health Connect'));
    await tester.pumpAndSettle();
    expect(opened, contains('settings'));
    // Luvat annettiin Health Connectissa: huomautus poistuu palattaessa.
    all = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(note, findsNothing);
  });

  testWidgets('kaikki sallittu: ei huomautusta', (tester) async {
    all = true;
    await show(tester);
    expect(find.textContaining('Testikello'), findsOneWidget);
    expect(note, findsNothing);
  });

  testWidgets('harjoitukset kielletty: kysytään lupaa ja kerrotaan, mikä on pakollinen', (tester) async {
    required = false;
    await show(tester);
    expect(find.text('Anna lupa'), findsOneWidget);
    expect(find.textContaining('Vain harjoitusten lupa on pakollinen'), findsOneWidget);
  });

  test('natiivipuoli: vain harjoitukset pakollisia, syke luetaan vain luvalla', () {
    const dir = 'android/app/src/main/kotlin/fi/somby/gievra';
    final bridge = File('$dir/HealthBridge.kt').readAsStringSync();
    expect(
      bridge,
      contains('requiredPermissions = setOf(HealthPermission.getReadPermission(ExerciseSessionRecord::class))'),
    );
    expect(bridge, contains('if (!hrAllowed) emptyList()'));
  });
}
