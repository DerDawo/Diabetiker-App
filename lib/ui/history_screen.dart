import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/entry.dart';
import '../domain/stats.dart';
import '../state/diary_controller.dart';
import 'entry_tile.dart';
import 'format.dart';
import 'widgets/glucose_chart.dart';

/// Verlauf der letzten 14 Tage als Kurve und als Liste nach Tagen.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  static const days = 14;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<DiaryController>();
    final s = c.settings;
    final now = c.now;
    final from = dayOf(now).subtract(const Duration(days: days - 1));
    final entries = c.lastDays(days);
    final byDay = <DateTime, List<Entry>>{};
    for (final e in c.entries) {
      byDay.putIfAbsent(dayOf(e.time), () => []).add(e);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Verlauf')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(
            'Blutzucker, letzte $days Tage',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          GlucoseChart(
            entries: entries,
            from: from,
            to: now,
            unit: s.unit,
            low: s.targetLow,
            high: s.targetHigh,
          ),
          const SizedBox(height: 16),
          if (byDay.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Noch keine Einträge', textAlign: TextAlign.center),
            ),
          for (final day in byDay.keys) ...[
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 4),
              child: Text(
                formatDay(day),
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            for (final e in byDay[day]!) EntryTile(entry: e),
          ],
        ],
      ),
    );
  }
}
