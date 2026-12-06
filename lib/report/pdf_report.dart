import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/entry.dart';
import '../domain/glucose_unit.dart';
import '../domain/stats.dart';

/// Arztbericht als PDF: Kennzahlen des Zeitraums und alle Einträge.
/// Wird ausschließlich auf dem Gerät erzeugt.
Future<Uint8List> buildDoctorReport({
  required List<Entry> entries,
  required int days,
  required DateTime now,
  required GlucoseUnit unit,
  required double low,
  required double high,
}) async {
  final stats = GlucoseStats.from(entries, low: low, high: high);
  final df = DateFormat('dd.MM.yyyy HH:mm', 'de_DE');
  final dDay = DateFormat('dd.MM.yyyy', 'de_DE');
  final from = dayOf(now).subtract(Duration(days: days - 1));
  String pct(double v) => '${(v * 100).round()} %';
  String value(Entry e) {
    if (e.value == null) return '';
    return e.type == EntryType.glucose
        ? '${unit.format(e.value!)} ${unit.label}'
        : '${e.value} ${e.type.unit}';
  }

  final insulin = entries
      .where(
        (e) =>
            e.type == EntryType.insulinBolus ||
            e.type == EntryType.insulinBasal,
      )
      .fold<double>(0, (sum, e) => sum + (e.value ?? 0));
  final carbs = entries
      .where((e) => e.type == EntryType.carbs)
      .fold<double>(0, (sum, e) => sum + (e.value ?? 0));

  final doc = pw.Document(title: 'Diabetes-Tagebuch');
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (context) => [
        pw.Header(
          level: 0,
          child: pw.Text(
            'Diabetes-Tagebuch: ${dDay.format(from)} bis ${dDay.format(now)}',
          ),
        ),
        pw.TableHelper.fromTextArray(
          headers: ['Kennzahl', 'Wert'],
          data: [
            ['Blutzuckerwerte', '${stats.count}'],
            if (stats.mean != null)
              ['Mittelwert', '${unit.format(stats.mean!)} ${unit.label}'],
            [
              'Im Zielbereich (${unit.format(low)}–${unit.format(high)})',
              pct(stats.inRange),
            ],
            ['Unter Zielbereich', pct(stats.below)],
            ['Über Zielbereich', pct(stats.above)],
            if (stats.gmi != null && stats.count >= 14)
              ['GMI (geschätzter HbA1c)', '${stats.gmi!.toStringAsFixed(1)} %'],
            [
              'Insulin gesamt / Tag (Ø)',
              '${(insulin / days).toStringAsFixed(1)} IE',
            ],
            ['Kohlenhydrate / Tag (Ø)', '${(carbs / days).round()} g'],
          ],
        ),
        pw.SizedBox(height: 20),
        pw.Text('Alle Einträge', style: pw.Theme.of(context).header2),
        pw.SizedBox(height: 8),
        pw.TableHelper.fromTextArray(
          headers: ['Zeit', 'Typ', 'Wert', 'Bezeichnung / Notiz'],
          cellStyle: const pw.TextStyle(fontSize: 9),
          data: [
            for (final e in entries)
              [
                df.format(e.time),
                e.type.label,
                value(e),
                [e.label, e.note].whereType<String>().join(' · '),
              ],
          ],
        ),
        pw.SizedBox(height: 16),
        pw.Text(
          'Selbst erfasste Daten. Kein Ersatz für ärztliche Diagnose oder Therapieentscheidungen.',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
      ],
    ),
  );
  return doc.save();
}
