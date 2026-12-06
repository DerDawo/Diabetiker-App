import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/settings_store.dart';
import '../domain/entry.dart';
import '../state/diary_controller.dart';
import 'glucose_profile.dart';
import 'meter_backend.dart';

enum MeterPhase { idle, scanning, syncing, done, error }

/// Ablauf: Messgerät suchen, koppeln, Werte übernehmen.
class MeterController extends ChangeNotifier {
  MeterController(this._backend, this._store, this._diary);

  final MeterBackend _backend;
  final SettingsStore _store;
  final DiaryController _diary;

  MeterPhase _phase = MeterPhase.idle;
  final List<FoundMeter> _found = [];
  String? _message;
  StreamSubscription<FoundMeter>? _scan;
  Timer? _scanTimeout;

  MeterPhase get phase => _phase;
  List<FoundMeter> get found => List.unmodifiable(_found);
  String? get message => _message;
  SavedMeter? get meter => _store.meter;
  bool get busy =>
      _phase == MeterPhase.scanning || _phase == MeterPhase.syncing;

  void startScan() {
    stopScan();
    _found.clear();
    _message = null;
    _phase = MeterPhase.scanning;
    notifyListeners();
    _scan = _backend.scan().listen((m) {
      _found.add(m);
      notifyListeners();
    }, onError: (Object e) => _fail(e));
    _scanTimeout = Timer(const Duration(seconds: 20), () {
      if (_phase == MeterPhase.scanning) {
        stopScan();
        _phase = MeterPhase.idle;
        if (_found.isEmpty) {
          _message = 'Kein Messgerät gefunden. Ist es im Kopplungsmodus?';
        }
        notifyListeners();
      }
    });
  }

  void stopScan() {
    _scanTimeout?.cancel();
    _scan?.cancel();
    _scan = null;
  }

  /// Übernimmt Werte vom angegebenen oder gespeicherten Gerät.
  /// Liefert die Anzahl neuer Einträge oder `null` bei Fehler.
  Future<int?> sync([FoundMeter? device]) async {
    final saved = _store.meter;
    final id = device?.id ?? saved?.id;
    if (id == null) return null;
    final isSameDevice = saved?.id == id;
    stopScan();
    _phase = MeterPhase.syncing;
    _message = null;
    notifyListeners();
    try {
      final records = await _backend.download(
        id,
        afterSequence: isSameDevice ? saved?.lastSequence : null,
      );
      final entries = [
        for (final r in records)
          if (r.mgdl != null && !r.isControlSolution)
            Entry(
              type: EntryType.glucose,
              time: r.time,
              value: r.mgdl!.roundToDouble(),
              source:
                  'meter:$id:${r.sequence}:${r.time.millisecondsSinceEpoch}',
            ),
      ];
      final added = await _diary.importEntries(entries);
      final lastSeq = records.isEmpty
          ? (isSameDevice ? saved?.lastSequence : null)
          : records.map((r) => r.sequence).reduce((a, b) => a > b ? a : b);
      await _store.saveMeter(
        SavedMeter(
          id: id,
          name: device?.name ?? saved?.name ?? 'Messgerät',
          lastSequence: lastSeq,
          lastSync: DateTime.now(),
        ),
      );
      _phase = MeterPhase.done;
      _message = added == 0
          ? 'Alles aktuell, keine neuen Werte.'
          : added == 1
          ? '1 neuer Wert übernommen.'
          : '$added neue Werte übernommen.';
      notifyListeners();
      return added;
    } catch (e) {
      _fail(e);
      return null;
    }
  }

  Future<void> forget() async {
    await _store.forgetMeter();
    _phase = MeterPhase.idle;
    _message = null;
    notifyListeners();
  }

  void _fail(Object e) {
    stopScan();
    _phase = MeterPhase.error;
    _message = e is MeterException ? e.message : 'Verbindung fehlgeschlagen. Messgerät in die Nähe halten und erneut versuchen.';
    debugPrint('Messgerät: $e');
    notifyListeners();
  }

  @override
  void dispose() {
    stopScan();
    super.dispose();
  }
}
