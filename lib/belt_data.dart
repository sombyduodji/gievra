import 'hr_calc.dart';
import 'models.dart';

// Sykevyön alkuperäiset tiedot talteen, kun ne muutetaan käsin tai korvataan kellon tiedoilla (käyttäjä 27.12.).
// Kopio otetaan ensimmäisestä muutoksesta, eivätkä myöhemmät muutokset koske siihen. Palautus poistaa kopion:
// tiedot ovat silloin taas alkuperäiset. Tiedostossa belt_*-rivit (ks. workoutToMarkdown).

const _beltSources = {'syke', 'nopeus'};

/// Kutsutaan juuri ennen kuin syke tai kalorit muuttuvat.
void keepBelt(Workout w) {
  if (w.belt != null || w.hrSource != 'sykevyö') return;
  final own = _beltSources.contains(w.kcalSource); // käsin kirjatut tai kellon kalorit eivät ole vyön
  w.belt = BeltData(
    hrAvg: w.hrAvg,
    hrMax: w.hrMax,
    kcal: own ? w.kcal : null,
    kcalSource: own ? w.kcalSource : null,
    series: w.hrSeries,
  );
}

/// Kalorit on vaihdettu käsin tai kellosta. Gievran oma uudelleenlasku (esim. matkan korjaus) ei ole vaihto.
bool _kcalReplaced(Workout w, BeltData b) => b.kcal != null && w.kcal != b.kcal && !_beltSources.contains(w.kcalSource);

bool canRestoreBelt(Workout w) {
  final b = w.belt;
  return b != null &&
      (w.hrAvg != b.hrAvg || w.hrMax != b.hrMax || !sameSeries(w.hrSeries, b.series) || _kcalReplaced(w, b));
}

void restoreBelt(Workout w) {
  final b = w.belt;
  if (b == null) return;
  if (_kcalReplaced(w, b)) {
    w
      ..kcal = b.kcal
      ..kcalSource = b.kcalSource;
  }
  w
    ..hrAvg = b.hrAvg
    ..hrMax = b.hrMax
    ..hrSeries = b.series
    ..hrSource = 'sykevyö'
    ..healthSource =
        null // kuten käsin muutettaessa: ei enää pelkkiä Health Connectin tietoja
    ..belt = null;
}
