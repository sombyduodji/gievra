import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treenipaivakirja/app_state.dart';
import 'package:treenipaivakirja/maps/places.dart';
import 'package:treenipaivakirja/maps/places_layer.dart';
import 'package:treenipaivakirja/ui/places_screen.dart';

// Liikuntapaikat-kartta (26.12.): ryhmät, haku lähimmästä ulospäin ja merkkien yhdistäminen. Paikat keksittyjä.

/// Laatat muistista; [read] kertoo lukujärjestyksen.
class _FakeCache extends PlaceCache {
  final Map<(int, int), List<MapPlace>> tiles;
  final read = <(int, int)>[];
  _FakeCache(this.tiles) : super(const []);
  @override
  int? get zoom => 15;
  @override
  List<MapPlace>? peek(int x, int y) => tiles[(x, y)] ?? const [];
  @override
  Future<void> load(int x, int y) async => read.add((x, y));
}

void main() {
  test('ryhmät lajin ja urheilulajin mukaan, radat ja muut kohteet pois', () {
    expect(placeGroup('fitness_station', 'fitness'), PlaceGroup.gym);
    expect(placeGroup('pitch', 'tennis'), PlaceGroup.games);
    expect(placeGroup('pitch', 'athletics'), PlaceGroup.gym);
    expect(placeGroup('pitch', 'ice_skating'), PlaceGroup.winter);
    expect(placeGroup('sports_centre', 'swimming'), PlaceGroup.swim);
    expect(placeGroup('shelter', ''), PlaceGroup.hike);
    expect(placeGroup('pitch', 'shooting'), isNull);
    expect(placeGroup('track', 'motor'), isNull);
    expect(placeGroup('toilets', ''), isNull);
  });

  test('jokaisella paikalla on nimi: tuntematon laji on urheilukenttä', () {
    expect(placeKindLabel(const MapPlace('pitch', '', 61, 25, 'tennis')), 'Tenniskenttä');
    expect(placeKindLabel(const MapPlace('pitch', '', 61, 25, 'teqball')), 'Urheilukenttä');
    expect(placeKindLabel(const MapPlace('sports_centre', '', 61, 25, 'skiing')), 'Hiihtokeskus');
    expect(
      [placeDistance(4), placeDistance(648), placeDistance(998), placeDistance(1240), placeDistance(12400)],
      ['0 m', '650 m', '1,0 km', '1,2 km', '12 km'],
    );
  });

  test('haku etenee keskeltä ulospäin, ei lue laattaa kahdesti ja laajenee vain tarvittaessa', () async {
    final c = _FakeCache(const {});
    final f = PlaceFinder(c);
    await f.focus(61, 25, enough: () => true);
    final near = c.read.length, first = c.read.first;
    int ring((int, int) t) => [(t.$1 - first.$1).abs(), (t.$2 - first.$2).abs()].reduce((a, b) => a > b ? a : b);
    for (var i = 1; i < near; i++) {
      expect(ring(c.read[i]), greaterThanOrEqualTo(ring(c.read[i - 1])));
    }
    expect(c.read.toSet().length, near);
    expect(ring(c.read.last) * .593, inInclusiveRange(9, 11), reason: 'noin 10 km');
    await f.focus(61, 25, enough: () => true);
    expect(c.read.length, near, reason: 'luetut laatat muistetaan');
    await f.focus(61, 25, enough: () => false);
    expect(ring(c.read.last) * .593, inInclusiveRange(24, 26), reason: 'vähän paikkoja: noin 25 km');
    expect(f.busy, isFalse);
  });

  test('uusi haku keskeyttää edellisen, eikä sama paikka tule kahdesti', () async {
    const a = MapPlace('beach', 'Testiranta', 61, 25), twin = MapPlace('beach', 'Testiranta', 61.0002, 25);
    final n = 1 << 15, x = ((25 + 180) / 360 * n).floor();
    final c = _FakeCache(const {});
    await PlaceFinder(c).focus(61, 25, enough: () => true);
    final y = c.read.first.$2;
    final d = _FakeCache({
      (x, y): const [a, twin],
      (x + 1, y): const [twin],
    });
    final f = PlaceFinder(d);
    final old = f.focus(61, 25), now = f.focus(61, 25, enough: () => true);
    await Future.wait([old, now]);
    expect(f.places, [a]);
    f.dispose();
  });

  test('merkit yhdistyvät kaukaa ja erottuvat läheltä, yhtään ei katoa', () {
    final many = [for (var i = 0; i < 30; i++) MapPlace('pitch', 'K$i', 61 + i * .0004, 25)];
    final far = PlaceMarkers.cluster(many, 11), close = PlaceMarkers.cluster(many, 16.2);
    expect(far.length, lessThan(6));
    expect(far.fold<int>(0, (s, g) => s + g.length), 30);
    expect(close.length, 30);
  });

  test('piilotetut ryhmät tallentuvat, oletuksena kaikki näkyvät', () {
    final s = Settings();
    expect(s.settingsToMarkdown(), isNot(contains('place_hidden')));
    s.placesHidden = {'swim', 'winter'};
    expect((Settings()..applyMarkdown(s.settingsToMarkdown())).placesHidden, {'swim', 'winter'});
  });

  testWidgets('jokaisella ryhmällä on nimi ja kuvake', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Column(
            children: [
              for (final g in PlaceGroup.values)
                Row(
                  children: [
                    Icon(placeGroupIcon(g), color: placeColor(context, g)),
                    Text(placeGroupLabel(g)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(Icon), findsNWidgets(PlaceGroup.values.length));
  });
}
