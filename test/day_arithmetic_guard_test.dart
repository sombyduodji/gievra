import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Kalenteripäivät lasketaan addDays-, daysBetween- ja sameClock-funktioilla. Duration(days:) on aina 24 h ja inDays
/// pyöristää alas, joten ne heittävät päivän kesäaikasiirtymän yli (yötesti 3.12.). Uusi käyttö: käytä noita
/// funktioita, tai jos 24 h on oikeasti tarkoitus (tai aika on UTC), lisää rivi tähän.
const _allowed = <String, int>{
  'lib/models.dart': 3, // daysBetween ja isoviikko: UTC
  'lib/stats.dart': 1, // UTC
  'lib/sleep.dart': 2, // hakujaksojen pilkkominen 90 vrk:n paloihin
  'lib/ui/hc_update.dart': 2, // viimeiset 30 vrk, ei päiväraja
  'lib/ui/health_import.dart': 1, // valitsimen vanhin päivä
  'lib/ui/stats_screen.dart': 1, // UTC
  'lib/ui/home.dart': 2, // UTC ja "kysytty viikon sisällä"
};

void main() {
  test('ei uusia Duration(days:)- tai inDays-laskuja lib-kansiossa', () {
    final re = RegExp(r'Duration\(\s*days:|\.inDays\b');
    final found = <String, int>{};
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final n = f
          .readAsLinesSync()
          .where((l) => !l.trimLeft().startsWith('//'))
          .fold(0, (sum, l) => sum + re.allMatches(l).length);
      if (n > 0) found[f.path.replaceAll(r'\', '/')] = n;
    }
    expect(found, _allowed);
  });
}
