import 'dart:io';

import 'package:diabetiker_app/data/backup.dart';
import 'package:diabetiker_app/data/database.dart';
import 'package:diabetiker_app/data/repository.dart';
import 'package:diabetiker_app/domain/entry.dart';
import 'package:diabetiker_app/domain/routine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Database db;
  late DiaryRepository repo;

  setUp(() async {
    db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    repo = DiaryRepository(db);
  });

  tearDown(() => db.close());

  test('Einträge speichern und nach Zeitraum laden', () async {
    await repo.addEntry(
      Entry(
        type: EntryType.glucose,
        time: DateTime(2026, 12, 1, 8),
        value: 110,
      ),
    );
    await repo.addEntry(
      Entry(type: EntryType.carbs, time: DateTime(2026, 12, 5, 12), value: 45),
    );
    await repo.addEntry(
      Entry(
        type: EntryType.glucose,
        time: DateTime(2026, 12, 5, 14),
        value: 160,
      ),
    );

    final recent = await repo.entriesBetween(
      DateTime(2026, 12, 4),
      DateTime(2026, 12, 6),
    );
    expect(recent.map((e) => e.value), [160, 45]);
  });

  test('zuletzt genutzte Werte sind eindeutig und neueste zuerst', () async {
    for (final (day, v) in [(1, 4.0), (2, 6.0), (3, 4.0), (4, 8.0)]) {
      await repo.addEntry(
        Entry(
          type: EntryType.insulinBolus,
          time: DateTime(2026, 12, day),
          value: v,
        ),
      );
    }
    expect(await repo.recentValues(EntryType.insulinBolus), [8, 4, 6]);
  });

  test('Routine löschen lässt Einträge bestehen', () async {
    final r = await repo.addRoutine(
      const Routine(
        name: 'Metformin',
        type: EntryType.medication,
        value: 1,
        hour: 8,
        minute: 0,
      ),
    );
    await repo.addEntry(r.toEntry(DateTime(2026, 12, 6, 8)));
    await repo.deleteRoutine(r.id!);
    final all = await repo.allEntries();
    expect(all, hasLength(1));
    expect(all.single.routineId, isNull);
    expect(all.single.label, 'Metformin');
  });

  test('Sicherung: kodieren, dekodieren, wiederherstellen', () async {
    final r = await repo.addRoutine(
      const Routine(
        name: 'Lantus',
        type: EntryType.insulinBasal,
        value: 12,
        hour: 22,
        minute: 0,
      ),
    );
    await repo.addEntry(r.toEntry(DateTime(2026, 12, 6, 22)));
    await repo.addEntry(
      Entry(
        type: EntryType.note,
        time: DateTime(2026, 12, 6),
        note: 'Sport "Laufen"',
      ),
    );

    final json = Backup.encode(await repo.allEntries(), await repo.routines());
    final decoded = Backup.decode(json);
    await repo.replaceAll([], []);
    expect(await repo.allEntries(), isEmpty);

    await repo.replaceAll(decoded.entries, decoded.routines);
    final restored = await repo.allEntries();
    expect(restored, hasLength(2));
    expect(restored.first.routineId, r.id);
    expect((await repo.routines()).single.name, 'Lantus');
  });

  test('ungültige Sicherung wird abgelehnt', () {
    expect(() => Backup.decode('{"format":"other"}'), throwsFormatException);
  });

  test('CSV maskiert Anführungszeichen', () {
    final csv = Backup.toCsv([
      Entry(
        type: EntryType.note,
        time: DateTime(2026, 12, 6),
        note: 'Sport "Laufen"',
      ),
    ]);
    expect(csv, contains('"Sport ""Laufen"""'));
  });

  test('Import überspringt bereits übernommene Werte', () async {
    Entry m(int seq) => Entry(
      type: EntryType.glucose,
      time: DateTime(2026, 12, 6, seq),
      value: 100.0 + seq,
      source: 'meter:AA:$seq',
    );
    expect(await repo.importEntries([m(1), m(2)]), 2);
    expect(await repo.importEntries([m(2), m(3)]), 1);
    expect(await repo.allEntries(), hasLength(3));
  });

  test('Migration von Version 1 auf 2 behält Daten', () async {
    final path = '${Directory.systemTemp.createTempSync().path}/v1.db';
    final v1 = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE routines (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, type TEXT NOT NULL, value REAL NOT NULL, hour INTEGER NOT NULL, minute INTEGER NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE entries (id INTEGER PRIMARY KEY AUTOINCREMENT, type TEXT NOT NULL, time INTEGER NOT NULL, value REAL, label TEXT, note TEXT, routine_id INTEGER)',
          );
          await db.insert('entries', {
            'type': 'glucose',
            'time': 0,
            'value': 99,
          });
        },
      ),
    );
    await v1.close();

    final v2 = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    final r = DiaryRepository(v2);
    expect((await r.allEntries()).single.value, 99);
    expect(
      await r.importEntries([
        Entry(
          type: EntryType.glucose,
          time: DateTime(2026),
          value: 1,
          source: 'x',
        ),
        Entry(
          type: EntryType.glucose,
          time: DateTime(2026),
          value: 1,
          source: 'x',
        ),
      ]),
      1,
    );
    await v2.close();
  });
}
