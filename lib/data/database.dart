import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Öffnet die lokale SQLite-Datenbank. Alle Daten bleiben auf dem Gerät;
/// es gibt keinen Server und keine Accounts.
class AppDatabase {
  static const _version = 2;

  static Future<Database> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), 'tagebuch.db');
    return f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: _version,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE routines (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              type TEXT NOT NULL,
              value REAL NOT NULL,
              hour INTEGER NOT NULL,
              minute INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE entries (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              type TEXT NOT NULL,
              time INTEGER NOT NULL,
              value REAL,
              label TEXT,
              note TEXT,
              routine_id INTEGER REFERENCES routines(id) ON DELETE SET NULL
            )
          ''');
          await db.execute('CREATE INDEX idx_entries_time ON entries(time)');
          await _v2(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) await _v2(db);
        },
      ),
    );
  }

  /// Version 2: Herkunft für Werte vom Messgerät, eindeutig gegen Duplikate.
  static Future<void> _v2(Database db) async {
    await db.execute('ALTER TABLE entries ADD COLUMN source TEXT');
    await db.execute(
      'CREATE UNIQUE INDEX idx_entries_source ON entries(source) '
      'WHERE source IS NOT NULL',
    );
  }
}
