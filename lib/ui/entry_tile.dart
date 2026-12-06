import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/entry.dart';
import '../state/diary_controller.dart';
import 'format.dart';
import 'theme.dart';

/// Eine Zeile im Tagebuch. Wischen löscht (mit Rückgängig).
class EntryTile extends StatelessWidget {
  const EntryTile({super.key, required this.entry});

  final Entry entry;

  @override
  Widget build(BuildContext context) {
    final c = context.read<DiaryController>();
    final s = c.settings;
    final isGlucose = entry.type == EntryType.glucose && entry.value != null;
    final subtitleParts = [
      if (entry.label != null) entry.label!,
      if (entry.note != null) entry.note!,
    ];
    return Dismissible(
      key: ValueKey('entry-${entry.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Theme.of(context).colorScheme.errorContainer,
        child: const Icon(Icons.delete_outline),
      ),
      onDismissed: (_) {
        c.deleteEntry(entry);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Eintrag gelöscht'),
            action: SnackBarAction(
              label: 'Rückgängig',
              onPressed: () => c.addEntry(entry),
            ),
          ),
        );
      },
      child: ListTile(
        leading: Icon(
          iconFor(entry.type.name),
          color: isGlucose
              ? glucoseColor(entry.value!, s.targetLow, s.targetHigh)
              : null,
        ),
        title: Text(
          entry.type.hasValue
              ? formatEntryValue(entry, s.unit)
              : entry.note ?? '',
        ),
        subtitle: subtitleParts.isEmpty || !entry.type.hasValue
            ? Text(entry.type.label)
            : Text('${entry.type.label} · ${subtitleParts.join(' · ')}'),
        trailing: Text(formatTime(entry.time)),
      ),
    );
  }
}
