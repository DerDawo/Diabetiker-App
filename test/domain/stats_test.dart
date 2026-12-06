import 'package:diabetiker_app/domain/entry.dart';
import 'package:diabetiker_app/domain/glucose_unit.dart';
import 'package:diabetiker_app/domain/stats.dart';
import 'package:flutter_test/flutter_test.dart';

Entry g(double v, [DateTime? t]) =>
    Entry(type: EntryType.glucose, time: t ?? DateTime(2026, 12, 6), value: v);

void main() {
  group('GlucoseStats', () {
    test('ohne Werte', () {
      final s = GlucoseStats.from([], low: 70, high: 180);
      expect(s.count, 0);
      expect(s.mean, isNull);
      expect(s.gmi, isNull);
    });

    test('Anteile im, unter und über dem Zielbereich', () {
      final s = GlucoseStats.from(
        [
          g(60),
          g(100),
          g(150),
          g(200),
          Entry(type: EntryType.carbs, time: DateTime(2026), value: 40),
        ],
        low: 70,
        high: 180,
      );
      expect(s.count, 4);
      expect(s.mean, 127.5);
      expect(s.below, 0.25);
      expect(s.inRange, 0.5);
      expect(s.above, 0.25);
    });

    test('Grenzwerte zählen als im Zielbereich', () {
      final s = GlucoseStats.from([g(70), g(180)], low: 70, high: 180);
      expect(s.inRange, 1);
    });

    test('GMI nach Bergenstal', () {
      final s = GlucoseStats.from([g(154)], low: 70, high: 180);
      expect(s.gmi, closeTo(6.99, 0.01));
    });
  });

  group('GlucoseUnit', () {
    test('Umrechnung mg/dl <-> mmol/l', () {
      expect(GlucoseUnit.mmol.fromMgdl(180), closeTo(9.99, 0.01));
      expect(GlucoseUnit.mmol.toMgdl(5.5), closeTo(99.1, 0.1));
      expect(GlucoseUnit.mgdl.format(123.4), '123');
      expect(GlucoseUnit.mmol.format(100), '5,5');
    });
  });

  group('computeStreak', () {
    final now = DateTime(2026, 12, 6, 20);
    DateTime daysAgo(int d) => DateTime(2026, 12, 6 - d, 9);

    test('keine Einträge', () {
      expect(computeStreak([], now: now).days, 0);
    });

    test('lückenlose Tage', () {
      final s = computeStreak([
        for (var i = 0; i < 5; i++) daysAgo(i),
      ], now: now);
      expect(s.days, 5);
      expect(s.jokerUsed, isFalse);
    });

    test('heute noch nichts eingetragen bricht die Serie nicht', () {
      final s = computeStreak([daysAgo(1), daysAgo(2), daysAgo(3)], now: now);
      expect(s.days, 3);
    });

    test('ein ausgelassener Tag wird mit Joker überbrückt', () {
      final s = computeStreak([
        daysAgo(0),
        daysAgo(1),
        daysAgo(3),
        daysAgo(4),
      ], now: now);
      expect(s.days, 4);
      expect(s.jokerUsed, isTrue);
    });

    test('zwei Lücken ohne neuen Joker beenden die Serie', () {
      final s = computeStreak([
        daysAgo(0),
        daysAgo(2),
        daysAgo(4),
        daysAgo(5),
      ], now: now);
      expect(s.days, 2);
    });

    test('nach sieben Tagen gibt es einen neuen Joker', () {
      final days = [
        for (var i = 0; i <= 7; i++) daysAgo(i), // 8 Tage
        // Lücke bei 8
        for (var i = 9; i <= 15; i++) daysAgo(i), // 7 Tage
        // Lücke bei 16
        daysAgo(17),
      ];
      // Erste Lücke (Tag 8) verbraucht den Startjoker, nach 7 weiteren Tagen
      // gibt es einen neuen für Tag 16.
      expect(computeStreak(days, now: now).days, 16);
    });

    test('mehrere Einträge am selben Tag zählen einmal', () {
      final s = computeStreak([daysAgo(0), daysAgo(0), daysAgo(1)], now: now);
      expect(s.days, 2);
    });
  });
}
