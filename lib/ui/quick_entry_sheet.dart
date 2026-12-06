import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/entry.dart';
import '../domain/glucose_unit.dart';
import '../state/diary_controller.dart';
import 'format.dart';
import 'theme.dart';

/// Öffnet die Schnelleingabe. Ziel: jeder Eintrag in wenigen Sekunden.
Future<void> showQuickEntry(
  BuildContext context, {
  EntryType initial = EntryType.glucose,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => QuickEntrySheet(initial: initial),
  );
}

/// Plausibilitätsgrenzen je Typ (in Speichereinheit).
const _limits = {
  EntryType.glucose: (min: 20.0, max: 600.0),
  EntryType.insulinBolus: (min: 0.0, max: 100.0),
  EntryType.insulinBasal: (min: 0.0, max: 200.0),
  EntryType.carbs: (min: 0.0, max: 500.0),
  EntryType.medication: (min: 0.0, max: 50.0),
};

class QuickEntrySheet extends StatefulWidget {
  const QuickEntrySheet({super.key, this.initial = EntryType.glucose});

  final EntryType initial;

  @override
  State<QuickEntrySheet> createState() => _QuickEntrySheetState();
}

class _QuickEntrySheetState extends State<QuickEntrySheet> {
  late EntryType _type = widget.initial;
  final _value = TextEditingController();
  final _label = TextEditingController();
  final _note = TextEditingController();
  DateTime? _time; // null = jetzt
  List<double> _recentValues = const [];
  List<String> _recentLabels = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSuggestions();
  }

  @override
  void dispose() {
    _value.dispose();
    _label.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadSuggestions() async {
    final c = context.read<DiaryController>();
    final values = await c.recentValues(_type);
    final labels = _type.hasLabel
        ? await c.recentLabels(_type)
        : const <String>[];
    if (!mounted) return;
    setState(() {
      _recentValues = values;
      _recentLabels = labels;
    });
  }

  GlucoseUnit get _unit => context.read<DiaryController>().settings.unit;

  String get _unitLabel =>
      _type == EntryType.glucose ? _unit.label : _type.unit;

  /// Wandelt die Eingabe in die Speichereinheit um und prüft sie.
  double? _parsedValue() {
    final raw = parseNumber(_value.text);
    if (raw == null) return null;
    return _type == EntryType.glucose ? _unit.toMgdl(raw) : raw;
  }

  String? _validate(double? v) {
    if (!_type.hasValue) {
      return _note.text.trim().isEmpty ? 'Bitte eine Notiz eingeben' : null;
    }
    if (v == null) return 'Bitte einen Wert eingeben';
    final l = _limits[_type]!;
    if (v < l.min || v > l.max) {
      final unit = _type == EntryType.glucose ? _unit : null;
      final min = unit?.format(l.min) ?? formatNumber(l.min);
      final max = unit?.format(l.max) ?? formatNumber(l.max);
      return 'Wert bitte zwischen $min und $max $_unitLabel';
    }
    if (_type.hasLabel && _label.text.trim().isEmpty) {
      return 'Bitte den Namen des Medikaments eingeben';
    }
    return null;
  }

  Future<void> _save({double? value}) async {
    final v = value ?? _parsedValue();
    final error = value == null ? _validate(v) : null;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    HapticFeedback.lightImpact();
    final entry = Entry(
      type: _type,
      time: _time ?? DateTime.now(),
      value: _type.hasValue ? v : null,
      label: _type.hasLabel ? _label.text.trim() : null,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    );
    final controller = context.read<DiaryController>();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    final saved = await controller.addEntry(entry);
    messenger.showSnackBar(
      SnackBar(
        content: Text('${entry.type.label} gespeichert'),
        action: SnackBarAction(
          label: 'Rückgängig',
          onPressed: () => controller.deleteEntry(saved),
        ),
      ),
    );
  }

  Future<void> _pickTime() async {
    final now = DateTime.now();
    final current = _time ?? now;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (picked == null) return;
    var t = DateTime(now.year, now.month, now.day, picked.hour, picked.minute);
    // Eine Uhrzeit in der Zukunft meint fast immer gestern Abend.
    if (t.isAfter(now)) t = t.subtract(const Duration(days: 1));
    setState(() => _time = t);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = _unit;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in EntryType.values)
                  ChoiceChip(
                    avatar: Icon(iconFor(t.name), size: 18),
                    label: Text(t.label),
                    selected: t == _type,
                    onSelected: (_) {
                      setState(() {
                        _type = t;
                        _value.clear();
                        _error = null;
                      });
                      _loadSuggestions();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 20),
            if (_type.hasLabel) ...[
              TextField(
                key: const Key('labelField'),
                controller: _label,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Medikament',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_recentLabels.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final l in _recentLabels)
                      ActionChip(
                        label: Text(l),
                        onPressed: () => setState(() => _label.text = l),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
            ],
            if (_type.hasValue)
              TextField(
                key: const Key('valueField'),
                controller: _value,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                style: theme.textTheme.displaySmall,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  suffixText: _unitLabel,
                  border: const OutlineInputBorder(),
                  errorText: _error,
                ),
                onSubmitted: (_) => _save(),
              )
            else
              TextField(
                key: const Key('noteField'),
                controller: _note,
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'Notiz',
                  border: const OutlineInputBorder(),
                  errorText: _error,
                ),
              ),
            if (_type.hasValue &&
                !_type.hasLabel &&
                _recentValues.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Mit einem Tipp erneut speichern',
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final v in _recentValues)
                    ActionChip(
                      label: Text(
                        _type == EntryType.glucose
                            ? '${unit.format(v)} ${unit.label}'
                            : '${formatNumber(v)} ${_type.unit}',
                      ),
                      onPressed: () => _save(value: v),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.schedule),
                  label: Text(_time == null ? 'Jetzt' : formatTime(_time!)),
                ),
                const Spacer(),
                if (_type.hasValue)
                  TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('Notiz'),
                        content: TextField(controller: _note, autofocus: true),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            child: const Text('Fertig'),
                          ),
                        ],
                      ),
                    ),
                    child: const Text('+ Notiz'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('saveButton'),
              onPressed: _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              child: const Text('Speichern'),
            ),
          ],
        ),
      ),
    );
  }
}
