import 'dart:async';
import 'dart:typed_data';

/// Bluetooth SIG Glucose Profile (GLP), unterstützt von vielen Messgeräten,
/// u. a. Accu-Chek Guide/Instant, Contour Next One, OneTouch Verio Reflect.
///
/// Spezifikation: Glucose Service 1.0 (GLS) und Glucose Profile 1.0 (GLP).
class GlucoseUuids {
  static const service = '1808';
  static const measurement = '2a18';
  static const context = '2a34';
  static const racp = '2a52';
}

/// Ein vom Messgerät gespeicherter Messwert.
class GlucoseRecord {
  const GlucoseRecord({
    required this.sequence,
    required this.time,
    required this.mgdl,
    required this.isControlSolution,
  });

  final int sequence;
  final DateTime time;

  /// Konzentration in mg/dl; `null`, wenn das Gerät keinen Wert liefert
  /// (z. B. Fehlermessung).
  final double? mgdl;

  /// Messungen mit Kontrolllösung gehören nicht ins Tagebuch.
  final bool isControlSolution;
}

/// Dekodiert einen IEEE-11073 16-bit SFLOAT. Liefert `null` für die
/// Sonderwerte NaN, NRes, ±INF und reserviert.
double? parseSfloat(int raw) {
  final mantissaRaw = raw & 0x0FFF;
  if (const {0x07FF, 0x0800, 0x07FE, 0x0802, 0x0801}.contains(mantissaRaw)) {
    return null;
  }
  var exponent = (raw >> 12) & 0x0F;
  if (exponent >= 0x08) exponent -= 0x10;
  var mantissa = mantissaRaw;
  if (mantissa >= 0x0800) mantissa -= 0x1000;
  var value = mantissa.toDouble();
  for (var i = 0; i < exponent.abs(); i++) {
    value = exponent > 0 ? value * 10 : value / 10;
  }
  return value;
}

/// Dekodiert die Glucose-Measurement-Characteristic (0x2A18).
GlucoseRecord? parseMeasurement(Uint8List b) {
  if (b.length < 10) return null;
  final data = ByteData.sublistView(b);
  final flags = b[0];
  final timeOffsetPresent = flags & 0x01 != 0;
  final concentrationPresent = flags & 0x02 != 0;
  final unitMolPerL = flags & 0x04 != 0;

  var offset = 1;
  final sequence = data.getUint16(offset, Endian.little);
  offset += 2;
  final year = data.getUint16(offset, Endian.little);
  final month = b[offset + 2];
  final day = b[offset + 3];
  final hour = b[offset + 4];
  final minute = b[offset + 5];
  final second = b[offset + 6];
  offset += 7;

  // Die Basiszeit ist die Uhrzeit des Messgeräts (Ortszeit).
  var time = DateTime(
    year,
    month == 0 ? 1 : month,
    day == 0 ? 1 : day,
    hour,
    minute,
    second,
  );
  if (timeOffsetPresent) {
    if (b.length < offset + 2) return null;
    time = time.add(Duration(minutes: data.getInt16(offset, Endian.little)));
    offset += 2;
  }

  double? mgdl;
  var control = false;
  if (concentrationPresent) {
    if (b.length < offset + 3) return null;
    final value = parseSfloat(data.getUint16(offset, Endian.little));
    final typeLocation = b[offset + 2];
    final type = typeLocation & 0x0F;
    final location = typeLocation >> 4;
    control = type == 0x0A || location == 0x04;
    if (value != null) {
      // kg/L -> mg/dl: ×100.000; mol/L -> mmol/L ×1000 -> mg/dl ×18,0182.
      mgdl = unitMolPerL ? value * 1000 * 18.0182 : value * 100000;
    }
  }
  return GlucoseRecord(
    sequence: sequence,
    time: time,
    mgdl: mgdl,
    isControlSolution: control,
  );
}

/// Antwort auf dem Record Access Control Point (0x2A52).
enum RacpStatus { success, noRecords, notSupported, failed }

/// Wertet eine RACP-Antwort aus. `null`, wenn es keine "Response Code"-
/// Antwort auf "Report Stored Records" ist.
RacpStatus? parseRacpResponse(Uint8List b) {
  if (b.length < 4 || b[0] != 0x06 || b[2] != 0x01) return null;
  return switch (b[3]) {
    0x01 => RacpStatus.success,
    0x06 => RacpStatus.noRecords,
    0x02 || 0x04 || 0x05 || 0x09 => RacpStatus.notSupported,
    _ => RacpStatus.failed,
  };
}

/// RACP: alle gespeicherten Werte senden.
const racpReportAll = [0x01, 0x01];

/// RACP: alle Werte mit Sequenznummer >= [sequence] senden.
List<int> racpReportFrom(int sequence) => [
  0x01,
  0x03,
  0x01,
  sequence & 0xFF,
  (sequence >> 8) & 0xFF,
];

/// Abstrakte Verbindung zu einem Messgerät, damit der Ablauf ohne echtes
/// Bluetooth testbar ist.
abstract class GlucoseMeterLink {
  Stream<Uint8List> get measurements;
  Stream<Uint8List> get racpResponses;
  Future<void> writeRacp(List<int> command);
}

class MeterException implements Exception {
  const MeterException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Lädt gespeicherte Werte vom Messgerät. Mit [afterSequence] nur neuere
/// Werte; unterstützt das Gerät den Filter nicht, werden alle geladen.
Future<List<GlucoseRecord>> downloadRecords(
  GlucoseMeterLink link, {
  int? afterSequence,
  Duration timeout = const Duration(seconds: 60),
}) async {
  Future<(RacpStatus, List<GlucoseRecord>)> run(List<int> command) async {
    final records = <GlucoseRecord>[];
    final done = Completer<RacpStatus>();
    final m = link.measurements.listen((bytes) {
      final r = parseMeasurement(bytes);
      if (r != null) records.add(r);
    });
    final r = link.racpResponses.listen((bytes) {
      final status = parseRacpResponse(bytes);
      if (status != null && !done.isCompleted) done.complete(status);
    });
    try {
      await link.writeRacp(command);
      final status = await done.future.timeout(
        timeout,
        onTimeout: () => throw const MeterException(
          'Das Messgerät antwortet nicht. Bitte erneut versuchen.',
        ),
      );
      return (status, records);
    } finally {
      await m.cancel();
      await r.cancel();
    }
  }

  var (status, records) = await run(
    afterSequence == null
        ? racpReportAll
        : racpReportFrom((afterSequence + 1) & 0xFFFF),
  );
  if (status == RacpStatus.notSupported && afterSequence != null) {
    (status, records) = await run(racpReportAll);
  }
  switch (status) {
    case RacpStatus.success:
    case RacpStatus.noRecords:
      // Kein Nachfiltern nach Sequenznummer: Diese läuft bei 65535 über.
      // Doppelte Werte verhindert die Datenbank über den Quellschlüssel.
      return records;
    case RacpStatus.notSupported:
    case RacpStatus.failed:
      throw const MeterException(
        'Das Messgerät konnte die Werte nicht senden.',
      );
  }
}
