import '../l10n.dart';
import 'cues.dart';
import 'cues_en.dart';
import 'cues_se.dart';

/// Liikkeen tekniikkavinkit käyttäjän kielellä. Saamenkielisessä käyttöliittymässä saameksi, suomeksi tai
/// englanniksi asetuksen mukaan (sama valinta kuin vammatilan ohjeilla).
List<String> cuesFor(String exercise) {
  if (isSami && healthTextLang == 'se') return exerciseCuesSe[exercise] ?? exerciseCues[exercise] ?? const [];
  final english = isEnglish || (isSami && healthTextLang == 'en');
  return (english ? exerciseCuesEn[exercise] : null) ?? exerciseCues[exercise] ?? const [];
}
