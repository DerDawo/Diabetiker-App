import 'package:shared_preferences/shared_preferences.dart';

import '../domain/glucose_unit.dart';

/// Einstellungen, lokal in SharedPreferences gespeichert.
class Settings {
  const Settings({
    this.unit = GlucoseUnit.mgdl,
    this.targetLow = 70,
    this.targetHigh = 180,
    this.gamification = true,
    this.disclaimerAccepted = false,
  });

  final GlucoseUnit unit;

  /// Zielbereich in mg/dl (Standard nach internationalem Konsens 70–180).
  final double targetLow;
  final double targetHigh;

  /// Serien und Wochenrückblick anzeigen. Lässt sich komplett abschalten.
  final bool gamification;
  final bool disclaimerAccepted;

  Settings copyWith({
    GlucoseUnit? unit,
    double? targetLow,
    double? targetHigh,
    bool? gamification,
    bool? disclaimerAccepted,
  }) => Settings(
    unit: unit ?? this.unit,
    targetLow: targetLow ?? this.targetLow,
    targetHigh: targetHigh ?? this.targetHigh,
    gamification: gamification ?? this.gamification,
    disclaimerAccepted: disclaimerAccepted ?? this.disclaimerAccepted,
  );
}

class SettingsStore {
  SettingsStore(this._prefs);

  final SharedPreferences _prefs;

  Settings load() => Settings(
    unit: GlucoseUnit.values.byName(
      _prefs.getString('unit') ?? GlucoseUnit.mgdl.name,
    ),
    targetLow: _prefs.getDouble('targetLow') ?? 70,
    targetHigh: _prefs.getDouble('targetHigh') ?? 180,
    gamification: _prefs.getBool('gamification') ?? true,
    disclaimerAccepted: _prefs.getBool('disclaimerAccepted') ?? false,
  );

  Future<void> save(Settings s) async {
    await _prefs.setString('unit', s.unit.name);
    await _prefs.setDouble('targetLow', s.targetLow);
    await _prefs.setDouble('targetHigh', s.targetHigh);
    await _prefs.setBool('gamification', s.gamification);
    await _prefs.setBool('disclaimerAccepted', s.disclaimerAccepted);
  }

  bool get cachedPro => _prefs.getBool('pro') ?? false;
  Future<void> setCachedPro(bool value) => _prefs.setBool('pro', value);
}
