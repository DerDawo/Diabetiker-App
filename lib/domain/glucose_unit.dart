/// Anzeigeeinheit für Blutzuckerwerte. Gespeichert wird immer mg/dl.
enum GlucoseUnit {
  mgdl('mg/dl'),
  mmol('mmol/l');

  const GlucoseUnit(this.label);

  final String label;

  static const double _factor = 18.0182;

  /// Wandelt einen gespeicherten mg/dl-Wert in diese Einheit um.
  double fromMgdl(double value) =>
      this == GlucoseUnit.mgdl ? value : value / _factor;

  /// Wandelt eine Eingabe in dieser Einheit nach mg/dl um.
  double toMgdl(double value) =>
      this == GlucoseUnit.mgdl ? value : value * _factor;

  /// Formatiert einen gespeicherten mg/dl-Wert für die Anzeige.
  String format(double valueMgdl) {
    final v = fromMgdl(valueMgdl);
    return this == GlucoseUnit.mgdl
        ? v.round().toString()
        : v.toStringAsFixed(1).replaceAll('.', ',');
  }
}
