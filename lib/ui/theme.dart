import 'package:material_ui/material_ui.dart';

/// Ruhige, kontrastreiche Farben. Bewusst kein Rot als Grundfarbe,
/// damit hohe Werte nicht schon optisch als "Fehler" wirken.
class AppColors {
  static const seed = Color(0xFF2A7F8F);
  static const inRange = Color(0xFF3B9C6B);
  static const low = Color(0xFFC2185B);
  static const high = Color(0xFFE0A030);
}

ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.seed,
    brightness: brightness,
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    visualDensity: VisualDensity.standard,
    cardTheme: const CardThemeData(margin: EdgeInsets.zero),
  );
}

Color glucoseColor(double mgdl, double low, double high) {
  if (mgdl < low) return AppColors.low;
  if (mgdl > high) return AppColors.high;
  return AppColors.inRange;
}

IconData iconFor(String typeName) => switch (typeName) {
  'glucose' => Icons.water_drop_outlined,
  'insulinBolus' => Icons.vaccines_outlined,
  'insulinBasal' => Icons.vaccines,
  'carbs' => Icons.restaurant_outlined,
  'medication' => Icons.medication_outlined,
  _ => Icons.notes_outlined,
};
