import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/entry.dart';
import '../meter/meter_controller.dart';
import '../state/diary_controller.dart';
import 'entry_tile.dart';
import 'format.dart';
import 'meter_screen.dart';
import 'quick_entry_sheet.dart';
import 'theme.dart';

/// Startbildschirm: aktueller Wert, offene Routinen, Serie, heutige Einträge
/// und eine große Eintragen-Taste.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<DiaryController>();
    final today = c.today;
    final open = c.openRoutinesToday;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Heute'),
        actions: const [_MeterButton()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('addEntry'),
        onPressed: () => showQuickEntry(context),
        icon: const Icon(Icons.add),
        label: const Text('Eintragen'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          const _CurrentValueCard(),
          if (open.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Routinen', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final r in open)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: Icon(iconFor(r.type.name)),
                    title: Text(r.name),
                    subtitle: Text(
                      '${r.timeLabel} · ${formatNumber(r.value)} ${r.type.unit}',
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: () => c.confirmRoutine(r),
                      child: const Text('Erledigt'),
                    ),
                  ),
                ),
              ),
          ],
          if (c.settings.gamification) ...[
            const SizedBox(height: 16),
            const _StreakCard(),
          ],
          const SizedBox(height: 16),
          Text(
            'Einträge heute',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (today.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Noch nichts eingetragen. Tippe auf „Eintragen“.',
                textAlign: TextAlign.center,
              ),
            )
          else
            for (final e in today) EntryTile(entry: e),
        ],
      ),
    );
  }
}

class _CurrentValueCard extends StatelessWidget {
  const _CurrentValueCard();

  @override
  Widget build(BuildContext context) {
    final c = context.watch<DiaryController>();
    final theme = Theme.of(context);
    final latest = c.latestGlucose;
    final s = c.settings;
    if (latest == null) {
      return Card(
        child: ListTile(
          contentPadding: const EdgeInsets.all(20),
          leading: const Icon(Icons.water_drop_outlined, size: 36),
          title: const Text('Noch kein Blutzuckerwert'),
          subtitle: const Text('Trage deinen ersten Wert ein.'),
          onTap: () => showQuickEntry(context, initial: EntryType.glucose),
        ),
      );
    }
    final delta = c.glucoseDelta;
    final color = glucoseColor(latest.value!, s.targetLow, s.targetHigh);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 12,
              height: 72,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        s.unit.format(latest.value!),
                        key: const Key('currentValue'),
                        style: theme.textTheme.displayMedium,
                      ),
                      const SizedBox(width: 6),
                      Text(s.unit.label, style: theme.textTheme.titleMedium),
                      if (delta != null) ...[
                        const SizedBox(width: 8),
                        Icon(
                          delta.abs() < 10
                              ? Icons.arrow_forward
                              : delta > 0
                              ? Icons.north_east
                              : Icons.south_east,
                        ),
                      ],
                    ],
                  ),
                  Text(
                    formatAgo(latest.time, c.now),
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard();

  @override
  Widget build(BuildContext context) {
    final c = context.watch<DiaryController>();
    final streak = c.streak;
    final theme = Theme.of(context);
    if (streak.days == 0) return const SizedBox.shrink();
    final text = streak.days == 1
        ? 'Tag 1 deiner Serie'
        : '${streak.days} Tage in Folge dabei';
    return Card(
      color: theme.colorScheme.secondaryContainer,
      child: ListTile(
        leading: const Icon(Icons.local_fire_department_outlined),
        title: Text(text, key: const Key('streakText')),
        subtitle: Text(
          streak.jokerUsed
              ? 'Ein Schontag wurde überbrückt. Kein Stress.'
              : 'Ein ausgelassener Tag bricht die Serie nicht.',
        ),
      ),
    );
  }
}

/// Übernimmt Werte vom gekoppelten Messgerät mit einem Tipp. Ohne
/// gekoppeltes Gerät öffnet er die Einrichtung.
class _MeterButton extends StatelessWidget {
  const _MeterButton();

  @override
  Widget build(BuildContext context) {
    final m = context.watch<MeterController>();
    if (m.phase == MeterPhase.syncing) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return IconButton(
      key: const Key('meterButton'),
      tooltip: m.meter == null
          ? 'Messgerät verbinden'
          : 'Werte vom Messgerät holen',
      icon: const Icon(Icons.bluetooth),
      onPressed: () async {
        if (m.meter == null) {
          await openMeterScreen(context);
          return;
        }
        final messenger = ScaffoldMessenger.of(context);
        await m.sync();
        if (m.message != null) {
          messenger.showSnackBar(SnackBar(content: Text(m.message!)));
        }
      },
    );
  }
}
