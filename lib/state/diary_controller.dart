import 'package:flutter/foundation.dart';

import '../data/repository.dart';
import '../data/settings_store.dart';
import '../domain/entry.dart';
import '../domain/routine.dart';
import '../domain/stats.dart';

/// Zentrale Zustandsverwaltung für Tagebuch, Routinen und Einstellungen.
class DiaryController extends ChangeNotifier {
  DiaryController(this._repo, this._settingsStore, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      _settings = _settingsStore.load();

  final DiaryRepository _repo;
  final SettingsStore _settingsStore;
  final DateTime Function() _clock;

  /// Wie weit zurück Einträge im Speicher gehalten werden.
  static const windowDays = 90;

  Settings _settings;
  List<Entry> _entries = const [];
  List<Routine> _routines = const [];

  Settings get settings => _settings;
  List<Entry> get entries => _entries;
  List<Routine> get routines => _routines;
  DateTime get now => _clock();

  Future<void> load() async {
    final now = _clock();
    final from = dayOf(now).subtract(const Duration(days: windowDays));
    _entries = await _repo.entriesBetween(
      from,
      now.add(const Duration(days: 1)),
    );
    _routines = await _repo.routines();
    notifyListeners();
  }

  Future<Entry> addEntry(Entry entry) async {
    final saved = await _repo.addEntry(entry);
    await load();
    return saved;
  }

  /// Übernimmt Einträge (z. B. vom Messgerät) ohne Duplikate.
  Future<int> importEntries(List<Entry> entries) async {
    final added = await _repo.importEntries(entries);
    if (added > 0) await load();
    return added;
  }

  Future<void> deleteEntry(Entry entry) async {
    if (entry.id == null) return;
    await _repo.deleteEntry(entry.id!);
    await load();
  }

  Future<void> addRoutine(Routine routine) async {
    await _repo.addRoutine(routine);
    await load();
  }

  Future<void> deleteRoutine(Routine routine) async {
    if (routine.id == null) return;
    await _repo.deleteRoutine(routine.id!);
    await load();
  }

  /// Bestätigt eine Routine für heute mit einem Tipp.
  Future<Entry> confirmRoutine(Routine routine) =>
      addEntry(routine.toEntry(_clock()));

  Future<void> updateSettings(Settings s) async {
    _settings = s;
    await _settingsStore.save(s);
    notifyListeners();
  }

  // ---- Abgeleitete Werte für die Oberfläche ----

  List<Entry> entriesOn(DateTime day) {
    final d = dayOf(day);
    return _entries.where((e) => dayOf(e.time) == d).toList();
  }

  List<Entry> get today => entriesOn(_clock());

  Entry? get latestGlucose {
    for (final e in _entries) {
      if (e.type == EntryType.glucose) return e;
    }
    return null;
  }

  /// Veränderung zum vorherigen Blutzuckerwert in mg/dl, sofern dieser
  /// höchstens drei Stunden zurückliegt.
  double? get glucoseDelta {
    final values = _entries
        .where((e) => e.type == EntryType.glucose)
        .take(2)
        .toList();
    if (values.length < 2) return null;
    if (values[0].time.difference(values[1].time) > const Duration(hours: 3)) {
      return null;
    }
    return values[0].value! - values[1].value!;
  }

  /// Routinen, die heute noch nicht bestätigt wurden, sortiert nach Uhrzeit.
  List<Routine> get openRoutinesToday {
    final confirmed = today.map((e) => e.routineId).whereType<int>().toSet();
    return _routines.where((r) => !confirmed.contains(r.id)).toList();
  }

  Streak get streak =>
      computeStreak(_entries.map((e) => e.time), now: _clock());

  List<Entry> lastDays(int days) {
    final from = dayOf(_clock()).subtract(Duration(days: days - 1));
    return _entries.where((e) => !e.time.isBefore(from)).toList();
  }

  GlucoseStats statsFor(int days) => GlucoseStats.from(
    lastDays(days),
    low: _settings.targetLow,
    high: _settings.targetHigh,
  );

  /// Statistik der Vorwoche (Tage 8–14 zurück) für den Wochenrückblick.
  GlucoseStats get previousWeekStats {
    final end = dayOf(_clock()).subtract(const Duration(days: 6));
    final start = end.subtract(const Duration(days: 7));
    return GlucoseStats.from(
      _entries.where((e) => !e.time.isBefore(start) && e.time.isBefore(end)),
      low: _settings.targetLow,
      high: _settings.targetHigh,
    );
  }

  Future<List<double>> recentValues(EntryType type) => _repo.recentValues(type);
  Future<List<String>> recentLabels(EntryType type) => _repo.recentLabels(type);
  Future<List<Entry>> allEntries() => _repo.allEntries();

  Future<void> restore(List<Entry> entries, List<Routine> routines) async {
    await _repo.replaceAll(entries, routines);
    await load();
  }
}
