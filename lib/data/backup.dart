import 'dart:convert';

import '../domain/entry.dart';
import '../domain/routine.dart';

/// Sicherung als JSON. Da es keine Accounts gibt, ist das der Weg, Daten
/// auf ein neues Gerät mitzunehmen (zusätzlich zur System-Sicherung von
/// Android bzw. iCloud).
class Backup {
  static const formatVersion = 1;

  static String encode(List<Entry> entries, List<Routine> routines) =>
      const JsonEncoder.withIndent('  ').convert({
        'format': 'diabetiker_app_backup',
        'version': formatVersion,
        'created': DateTime.now().toIso8601String(),
        'routines': routines.map((r) => r.toMap()).toList(),
        'entries': entries.map((e) => e.toMap()).toList(),
      });

  static ({List<Entry> entries, List<Routine> routines}) decode(String json) {
    final data = jsonDecode(json) as Map<String, Object?>;
    if (data['format'] != 'diabetiker_app_backup') {
      throw const FormatException('Keine gültige Sicherungsdatei');
    }
    final routines = (data['routines'] as List)
        .cast<Map<String, Object?>>()
        .map(Routine.fromMap)
        .toList();
    final entries = (data['entries'] as List)
        .cast<Map<String, Object?>>()
        .map(Entry.fromMap)
        .toList();
    return (entries: entries, routines: routines);
  }

  /// CSV für Tabellenkalkulation oder Arzt.
  static String toCsv(List<Entry> entries) {
    final b = StringBuffer('Zeit;Typ;Wert;Einheit;Bezeichnung;Notiz\n');
    for (final e in entries) {
      String esc(String? s) => '"${(s ?? '').replaceAll('"', '""')}"';
      b.writeln(
        [
          e.time.toIso8601String(),
          e.type.label,
          e.value?.toString().replaceAll('.', ',') ?? '',
          e.type.unit,
          esc(e.label),
          esc(e.note),
        ].join(';'),
      );
    }
    return b.toString();
  }
}
