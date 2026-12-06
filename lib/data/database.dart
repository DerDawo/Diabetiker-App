import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Öffnet die lokale SQLite-Datenbank. Alle Daten bleiben auf dem Gerät;
/// es gibt keinen Server und keine Accounts.
class AppDatabase {
  static const _version = 1;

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
        },
      ),
    );
  }
}
