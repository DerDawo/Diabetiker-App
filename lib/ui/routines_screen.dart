import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/entry.dart';
import '../domain/routine.dart';
import '../purchase/pro_controller.dart';
import '../state/diary_controller.dart';
import 'format.dart';
import 'paywall_screen.dart';
import 'theme.dart';

/// Kostenlos nutzbare Anzahl an Routinen.
const freeRoutineLimit = 2;

class RoutinesScreen extends StatelessWidget {
  const RoutinesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<DiaryController>();
    final pro = context.watch<ProController>();
    final routines = c.routines;
    return Scaffold(
      appBar: AppBar(title: const Text('Routinen')),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          if (!pro.isPro && routines.length >= freeRoutineLimit) {
            openPaywall(context);
            return;
          }
          showDialog<void>(
            context: context,
            builder: (_) => const _RoutineDialog(),
          );
        },
        child: const Icon(Icons.add),
      ),
      body: routines.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Routinen sind Dinge, die du jeden Tag gleich machst, z. B. '
                '„Metformin morgens“ oder „Basal-Insulin abends“. Sie erscheinen '
                'auf dem Startbildschirm und werden mit einem Tipp bestätigt.',
                textAlign: TextAlign.center,
              ),
            )
          : ListView(
              children: [
                for (final r in routines)
                  ListTile(
                    leading: Icon(iconFor(r.type.name)),
                    title: Text(r.name),
                    subtitle: Text(
                      '${r.timeLabel} · ${formatNumber(r.value)} ${r.type.unit}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Löschen',
                      onPressed: () => c.deleteRoutine(r),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _RoutineDialog extends StatefulWidget {
  const _RoutineDialog();

  @override
  State<_RoutineDialog> createState() => _RoutineDialogState();
}

class _RoutineDialogState extends State<_RoutineDialog> {
  final _name = TextEditingController();
  final _value = TextEditingController(text: '1');
  EntryType _type = EntryType.medication;
  TimeOfDay _time = const TimeOfDay(hour: 8, minute: 0);

  @override
  void dispose() {
    _name.dispose();
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Neue Routine'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<EntryType>(
              segments: const [
                ButtonSegment(
                  value: EntryType.medication,
                  label: Text('Tablette'),
                ),
                ButtonSegment(
                  value: EntryType.insulinBasal,
                  label: Text('Basal'),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            TextField(
              controller: _value,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Menge',
                suffixText: _type.unit,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.schedule),
              label: Text(_time.format(context)),
              onPressed: () async {
                final t = await showTimePicker(
                  context: context,
                  initialTime: _time,
                );
                if (t != null) setState(() => _time = t);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: () {
            final value = parseNumber(_value.text);
            final name = _name.text.trim();
            if (name.isEmpty || value == null || value <= 0) return;
            context.read<DiaryController>().addRoutine(
              Routine(
                name: name,
                type: _type,
                value: value,
                hour: _time.hour,
                minute: _time.minute,
              ),
            );
            Navigator.pop(context);
          },
          child: const Text('Speichern'),
        ),
      ],
    );
  }
}
