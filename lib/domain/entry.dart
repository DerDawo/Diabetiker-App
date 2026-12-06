/// Ein einzelner Tagebucheintrag.
///
/// Blutzucker wird intern immer in mg/dl gespeichert und erst in der
/// Oberfläche in die vom Nutzer gewählte Einheit umgerechnet.
enum EntryType {
  glucose('Blutzucker', 'mg/dl'),
  insulinBolus('Bolus-Insulin', 'IE'),
  insulinBasal('Basal-Insulin', 'IE'),
  carbs('Kohlenhydrate', 'g'),
  medication('Medikament', 'Stk.'),
  note('Notiz', '');

  const EntryType(this.label, this.unit);

  final String label;
  final String unit;

  /// Ob für diesen Typ ein Zahlenwert erfasst wird.
  bool get hasValue => this != EntryType.note;

  /// Ob für diesen Typ eine Bezeichnung (z. B. Medikamentenname) sinnvoll ist.
  bool get hasLabel => this == EntryType.medication;
}

class Entry {
  const Entry({
    this.id,
    required this.type,
    required this.time,
    this.value,
    this.label,
    this.note,
    this.routineId,
    this.source,
  });

  final int? id;
  final EntryType type;
  final DateTime time;
  final double? value;
  final String? label;
  final String? note;

  /// Gesetzt, wenn der Eintrag durch Bestätigen einer Routine entstanden ist.
  final int? routineId;

  /// Herkunft bei automatisch übernommenen Werten, z. B.
  /// `meter:<geräte-id>:<sequenz>:<zeit>`. Eindeutig, verhindert Duplikate.
  final String? source;

  Entry copyWith({int? id}) => Entry(
    id: id ?? this.id,
    type: type,
    time: time,
    value: value,
    label: label,
    note: note,
    routineId: routineId,
    source: source,
  );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'type': type.name,
    'time': time.millisecondsSinceEpoch,
    'value': value,
    'label': label,
    'note': note,
    'routine_id': routineId,
    'source': source,
  };

  factory Entry.fromMap(Map<String, Object?> map) => Entry(
    id: map['id'] as int?,
    type: EntryType.values.byName(map['type'] as String),
    time: DateTime.fromMillisecondsSinceEpoch(map['time'] as int),
    value: (map['value'] as num?)?.toDouble(),
    label: map['label'] as String?,
    note: map['note'] as String?,
    routineId: map['routine_id'] as int?,
    source: map['source'] as String?,
  );
}
