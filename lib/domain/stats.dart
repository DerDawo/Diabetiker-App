import 'entry.dart';

/// Reine Rechenfunktionen ohne Abhängigkeit zu Flutter, damit sie leicht
/// testbar sind.
class GlucoseStats {
  const GlucoseStats({
    required this.count,
    required this.mean,
    required this.inRange,
    required this.below,
    required this.above,
  });

  final int count;
  final double? mean;

  /// Anteile (0..1) der Messungen im, unter und über dem Zielbereich.
  final double inRange;
  final double below;
  final double above;

  /// Glukose-Management-Indikator (geschätzter HbA1c in %), nach
  /// Bergenstal et al. 2018: GMI = 3,31 + 0,02392 × Mittelwert (mg/dl).
  /// Nur aussagekräftig bei ausreichend vielen Werten (idealerweise CGM).
  double? get gmi => mean == null ? null : 3.31 + 0.02392 * mean!;

  static GlucoseStats from(
    Iterable<Entry> entries, {
    required double low,
    required double high,
  }) {
    final values = entries
        .where((e) => e.type == EntryType.glucose && e.value != null)
        .map((e) => e.value!)
        .toList();
    if (values.isEmpty) {
      return const GlucoseStats(
        count: 0,
        mean: null,
        inRange: 0,
        below: 0,
        above: 0,
      );
    }
    final n = values.length;
    final below = values.where((v) => v < low).length;
    final above = values.where((v) => v > high).length;
    return GlucoseStats(
      count: n,
      mean: values.reduce((a, b) => a + b) / n,
      inRange: (n - below - above) / n,
      below: below / n,
      above: above / n,
    );
  }
}

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

/// Ergebnis der Serien-Berechnung.
class Streak {
  const Streak({required this.days, required this.jokerUsed});

  /// Anzahl der Tage mit mindestens einem Eintrag in der aktuellen Serie.
  final int days;

  /// Ob innerhalb der Serie ein Schontag ("Joker") verbraucht wurde.
  final bool jokerUsed;
}

/// Berechnet eine nachsichtige Serie von Tagen mit mindestens einem Eintrag.
///
/// Regeln, damit die Serie motiviert statt Druck zu machen:
/// * Der heutige Tag bricht die Serie nie: wer heute noch nichts eingetragen
///   hat, behält die Serie von gestern.
/// * Ein einzelner ausgelassener Tag wird mit einem Joker überbrückt. Nach
///   sieben gezählten Tagen steht wieder ein Joker bereit.
/// * Erst zwei Lücken ohne Joker beenden die Serie.
Streak computeStreak(Iterable<DateTime> entryTimes, {required DateTime now}) {
  final days = entryTimes.map(dayOf).toSet();
  if (days.isEmpty) return const Streak(days: 0, jokerUsed: false);

  var cursor = dayOf(now);
  var count = 0;
  var jokers = 1;
  var sinceJoker = 0;
  var jokerUsed = false;

  if (!days.contains(cursor)) {
    cursor = cursor.subtract(const Duration(days: 1));
  }
  final earliest = days.reduce((a, b) => a.isBefore(b) ? a : b);

  while (!cursor.isBefore(earliest)) {
    if (days.contains(cursor)) {
      count++;
      sinceJoker++;
      if (sinceJoker >= 7 && jokers == 0) {
        jokers = 1;
        sinceJoker = 0;
      }
    } else if (jokers > 0) {
      jokers--;
      sinceJoker = 0;
      jokerUsed = true;
    } else {
      break;
    }
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return Streak(days: count, jokerUsed: jokerUsed);
}
