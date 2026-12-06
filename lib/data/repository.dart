import 'package:sqflite/sqflite.dart';

import '../domain/entry.dart';
import '../domain/routine.dart';

/// Zugriff auf Einträge und Routinen in der lokalen Datenbank.
class DiaryRepository {
  DiaryRepository(this._db);

  final Database _db;

  Future<Entry> addEntry(Entry entry) async {
    final id = await _db.insert('entries', entry.toMap());
    return entry.copyWith(id: id);
  }

  /// Übernimmt Einträge und überspringt solche, deren `source` schon
  /// existiert. Liefert die Anzahl neu gespeicherter Einträge.
  Future<int> importEntries(List<Entry> entries) async {
    var added = 0;
    await _db.transaction((txn) async {
      for (final e in entries) {
        if (e.source != null) {
          final existing = await txn.query(
            'entries',
            columns: ['id'],
            where: 'source = ?',
            whereArgs: [e.source],
          );
          if (existing.isNotEmpty) continue;
        }
        await txn.insert('entries', e.toMap());
        added++;
      }
    });
    return added;
  }

  Future<void> deleteEntry(int id) =>
      _db.delete('entries', where: 'id = ?', whereArgs: [id]);

  /// Einträge im Zeitraum [from, to), neueste zuerst.
  Future<List<Entry>> entriesBetween(DateTime from, DateTime to) async {
    final rows = await _db.query(
      'entries',
      where: 'time >= ? AND time < ?',
      whereArgs: [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
      orderBy: 'time DESC',
    );
    return rows.map(Entry.fromMap).toList();
  }

  Future<List<Entry>> allEntries() async {
    final rows = await _db.query('entries', orderBy: 'time DESC');
    return rows.map(Entry.fromMap).toList();
  }

  /// Die zuletzt verwendeten, unterschiedlichen Werte eines Typs. Dient als
  /// Ein-Tipp-Vorschläge in der Schnelleingabe.
  Future<List<double>> recentValues(EntryType type, {int limit = 4}) async {
    final rows = await _db.rawQuery(
      'SELECT value, MAX(time) AS t FROM entries '
      'WHERE type = ? AND value IS NOT NULL '
      'GROUP BY value ORDER BY t DESC LIMIT ?',
      [type.name, limit],
    );
    return rows.map((r) => (r['value'] as num).toDouble()).toList();
  }

  /// Zuletzt verwendete Bezeichnungen (z. B. Medikamentennamen).
  Future<List<String>> recentLabels(EntryType type, {int limit = 4}) async {
    final rows = await _db.rawQuery(
      'SELECT label, MAX(time) AS t FROM entries '
      'WHERE type = ? AND label IS NOT NULL AND label != "" '
      'GROUP BY label ORDER BY t DESC LIMIT ?',
      [type.name, limit],
    );
    return rows.map((r) => r['label'] as String).toList();
  }

  Future<Routine> addRoutine(Routine routine) async {
    final id = await _db.insert('routines', routine.toMap());
    return routine.copyWith(id: id);
  }

  Future<void> deleteRoutine(int id) =>
      _db.delete('routines', where: 'id = ?', whereArgs: [id]);

  Future<List<Routine>> routines() async {
    final rows = await _db.query('routines', orderBy: 'hour, minute');
    return rows.map(Routine.fromMap).toList();
  }

  /// Ersetzt alle Daten, z. B. beim Wiederherstellen einer Sicherung.
  Future<void> replaceAll(List<Entry> entries, List<Routine> routines) async {
    await _db.transaction((txn) async {
      await txn.delete('entries');
      await txn.delete('routines');
      for (final r in routines) {
        await txn.insert('routines', r.toMap());
      }
      for (final e in entries) {
        await txn.insert('entries', e.toMap());
      }
    });
  }
}
