import 'package:intl/intl.dart';

import '../domain/entry.dart';
import '../domain/glucose_unit.dart';

final _time = DateFormat('HH:mm', 'de_DE');
final _day = DateFormat('EEEE, d. MMMM', 'de_DE');

String formatTime(DateTime t) => _time.format(t);
String formatDay(DateTime t) => _day.format(t);

String formatNumber(double v) => v == v.roundToDouble()
    ? v.toInt().toString()
    : v.toStringAsFixed(1).replaceAll('.', ',');

/// "vor 5 Min.", "vor 2 Std." oder die Uhrzeit.
String formatAgo(DateTime t, DateTime now) {
  final d = now.difference(t);
  if (d.inMinutes < 1) return 'gerade eben';
  if (d.inMinutes < 60) return 'vor ${d.inMinutes} Min.';
  if (d.inHours < 12) return 'vor ${d.inHours} Std.';
  return formatTime(t);
}

String formatEntryValue(Entry e, GlucoseUnit unit) {
  if (!e.type.hasValue || e.value == null) return '';
  if (e.type == EntryType.glucose) {
    return '${unit.format(e.value!)} ${unit.label}';
  }
  return '${formatNumber(e.value!)} ${e.type.unit}';
}

/// Parst deutsche Zahleneingaben ("5,5" oder "5.5").
double? parseNumber(String s) => double.tryParse(s.trim().replaceAll(',', '.'));
