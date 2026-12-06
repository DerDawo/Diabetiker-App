import 'entry.dart';

/// Wiederkehrende Einnahme, z. B. "Metformin 1000, morgens 8:00".
///
/// Routinen erscheinen auf dem Startbildschirm und werden mit einem Tipp
/// bestätigt, statt jeden Tag neu eingetragen zu werden.
class Routine {
  const Routine({
    this.id,
    required this.name,
    required this.type,
    required this.value,
    required this.hour,
    required this.minute,
  });

  final int? id;
  final String name;
  final EntryType type;
  final double value;
  final int hour;
  final int minute;

  String get timeLabel =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  DateTime dueOn(DateTime day) =>
      DateTime(day.year, day.month, day.day, hour, minute);

  Entry toEntry(DateTime time) =>
      Entry(type: type, time: time, value: value, label: name, routineId: id);

  Routine copyWith({int? id}) => Routine(
    id: id ?? this.id,
    name: name,
    type: type,
    value: value,
    hour: hour,
    minute: minute,
  );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'name': name,
    'type': type.name,
    'value': value,
    'hour': hour,
    'minute': minute,
  };

  factory Routine.fromMap(Map<String, Object?> map) => Routine(
    id: map['id'] as int?,
    name: map['name'] as String,
    type: EntryType.values.byName(map['type'] as String),
    value: (map['value'] as num).toDouble(),
    hour: map['hour'] as int,
    minute: map['minute'] as int,
  );
}
