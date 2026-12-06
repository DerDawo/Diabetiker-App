import 'dart:async';
import 'dart:typed_data';

import 'package:diabetiker_app/meter/glucose_profile.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List bytes(List<int> b) => Uint8List.fromList(b);

/// Basiszeit 06.12.2026 08:30:00 als GLS-Bytes.
const baseTime = [0xEA, 0x07, 12, 6, 8, 30, 0];

class FakeLink implements GlucoseMeterLink {
  FakeLink(this.respond);

  /// Liefert zu einem RACP-Kommando die Messungen und die Antwort.
  final (List<List<int>>, List<int>) Function(List<int> command) respond;
  final commands = <List<int>>[];
  final _m = StreamController<Uint8List>.broadcast();
  final _r = StreamController<Uint8List>.broadcast();

  @override
  Stream<Uint8List> get measurements => _m.stream;
  @override
  Stream<Uint8List> get racpResponses => _r.stream;

  @override
  Future<void> writeRacp(List<int> command) async {
    commands.add(command);
    final (ms, response) = respond(command);
    scheduleMicrotask(() {
      for (final m in ms) {
        _m.add(bytes(m));
      }
      _r.add(bytes(response));
    });
  }
}

List<int> measurement(int seq, int sfloat, {int typeLocation = 0x11}) => [
  0x02,
  seq & 0xFF,
  seq >> 8,
  ...baseTime,
  sfloat & 0xFF,
  sfloat >> 8,
  typeLocation,
];

void main() {
  group('SFLOAT', () {
    test('positive und negative Exponenten', () {
      expect(parseSfloat(0xB078), closeTo(0.00120, 1e-9)); // 120 × 10^-5
      expect(parseSfloat(0x0064), 100);
      expect(parseSfloat(0x1005), 50);
    });

    test('negative Mantisse', () {
      expect(parseSfloat(0x0FFF), -1);
    });

    test('Sonderwerte ergeben null', () {
      for (final v in [0x07FF, 0x0800, 0x07FE, 0x0802, 0x0801]) {
        expect(parseSfloat(v), isNull);
      }
    });
  });

  group('Glucose Measurement', () {
    test('kg/L wird zu mg/dl', () {
      final r = parseMeasurement(bytes(measurement(1, 0xB078)))!;
      expect(r.sequence, 1);
      expect(r.time, DateTime(2026, 12, 6, 8, 30));
      expect(r.mgdl, closeTo(120, 1e-6));
      expect(r.isControlSolution, isFalse);
    });

    test('mol/L wird zu mg/dl', () {
      // 67 × 10^-4 mol/L = 6,7 mmol/l
      final b = measurement(2, 0xC043)..[0] = 0x06;
      expect(parseMeasurement(bytes(b))!.mgdl, closeTo(120.7, 0.1));
    });

    test('Zeitversatz wird addiert', () {
      final b = [0x03, 5, 0, ...baseTime, 60, 0, 0x78, 0xB0, 0x11];
      expect(parseMeasurement(bytes(b))!.time, DateTime(2026, 12, 6, 9, 30));
    });

    test('Kontrolllösung wird erkannt', () {
      final r = parseMeasurement(
        bytes(measurement(3, 0xB078, typeLocation: 0x1A)),
      )!;
      expect(r.isControlSolution, isTrue);
    });

    test('ohne Konzentration kein Wert', () {
      final r = parseMeasurement(bytes([0x00, 4, 0, ...baseTime]))!;
      expect(r.mgdl, isNull);
    });

    test('zu kurze Daten werden verworfen', () {
      expect(parseMeasurement(bytes([0x02, 1, 0])), isNull);
    });
  });

  group('RACP', () {
    test('Kommandos', () {
      expect(racpReportAll, [0x01, 0x01]);
      expect(racpReportFrom(0x0102), [0x01, 0x03, 0x01, 0x02, 0x01]);
    });

    test('Antworten', () {
      expect(parseRacpResponse(bytes([6, 0, 1, 1])), RacpStatus.success);
      expect(parseRacpResponse(bytes([6, 0, 1, 6])), RacpStatus.noRecords);
      expect(parseRacpResponse(bytes([6, 0, 1, 4])), RacpStatus.notSupported);
      expect(parseRacpResponse(bytes([5, 0, 3, 0])), isNull);
    });
  });

  group('downloadRecords', () {
    test('lädt alle Werte beim ersten Mal', () async {
      final link = FakeLink(
        (_) => ([measurement(1, 0xB078), measurement(2, 0xB064)], [6, 0, 1, 1]),
      );
      final records = await downloadRecords(link);
      expect(link.commands.single, racpReportAll);
      expect(records.map((r) => r.sequence), [1, 2]);
    });

    test('lädt nur neuere Werte ab der letzten Sequenz', () async {
      final link = FakeLink((_) => ([measurement(8, 0xB078)], [6, 0, 1, 1]));
      await downloadRecords(link, afterSequence: 7);
      expect(link.commands.single, racpReportFrom(8));
    });

    test(
      'fällt auf "alle" zurück, wenn der Filter nicht unterstützt wird',
      () async {
        final link = FakeLink(
          (cmd) => cmd[1] == 0x03
              ? (const <List<int>>[], [6, 0, 1, 4])
              : ([measurement(1, 0xB078)], [6, 0, 1, 1]),
        );
        final records = await downloadRecords(link, afterSequence: 7);
        expect(link.commands, [racpReportFrom(8), racpReportAll]);
        expect(records, hasLength(1));
      },
    );

    test('keine Werte ist kein Fehler', () async {
      final link = FakeLink((_) => (const <List<int>>[], [6, 0, 1, 6]));
      expect(await downloadRecords(link), isEmpty);
    });

    test('Fehler des Geräts wird gemeldet', () async {
      final link = FakeLink((_) => (const <List<int>>[], [6, 0, 1, 3]));
      expect(downloadRecords(link), throwsA(isA<MeterException>()));
    });

    test('keine Antwort führt zu Zeitüberschreitung', () async {
      final link = _SilentLink();
      expect(
        downloadRecords(link, timeout: const Duration(milliseconds: 50)),
        throwsA(isA<MeterException>()),
      );
    });
  });
}

class _SilentLink implements GlucoseMeterLink {
  @override
  Stream<Uint8List> get measurements => const Stream.empty();
  @override
  Stream<Uint8List> get racpResponses => const Stream.empty();
  @override
  Future<void> writeRacp(List<int> command) async {}
}
