import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/stats.dart';
import '../purchase/pro_controller.dart';
import '../report/pdf_report.dart';
import '../state/diary_controller.dart';
import 'paywall_screen.dart';
import 'share_helper.dart';
import 'theme.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  static const ranges = [7, 14, 30, 90];

  /// Kostenlos verfügbare Zeiträume; längere sind Pro.
  static const freeRanges = {7, 14};

  int _days = 14;

  Future<void> _exportPdf() async {
    final c = context.read<DiaryController>();
    final s = c.settings;
    final bytes = await buildDoctorReport(
      entries: c.lastDays(_days),
      days: _days,
      now: c.now,
      unit: s.unit,
      low: s.targetLow,
      high: s.targetHigh,
    );
    final stamp = DateFormat('yyyy-MM-dd').format(c.now);
    await shareFile('Diabetes-Bericht_$stamp.pdf', bytes, 'application/pdf');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<DiaryController>();
    final pro = context.watch<ProController>();
    final s = c.settings;
    final stats = c.statsFor(_days);
    final theme = Theme.of(context);
    String pct(double v) => '${(v * 100).round()} %';

    return Scaffold(
      appBar: AppBar(title: const Text('Statistik')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<int>(
            segments: [
              for (final d in ranges)
                ButtonSegment(
                  value: d,
                  label: Text('$d T'),
                  icon: !pro.isPro && !freeRanges.contains(d)
                      ? const Icon(Icons.lock_outline, size: 16)
                      : null,
                ),
            ],
            selected: {_days},
            onSelectionChanged: (sel) {
              final d = sel.first;
              if (!pro.isPro && !freeRanges.contains(d)) {
                openPaywall(context);
                return;
              }
              setState(() => _days = d);
            },
          ),
          const SizedBox(height: 16),
          if (stats.count == 0)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Für diesen Zeitraum gibt es noch keine Blutzuckerwerte.',
                textAlign: TextAlign.center,
              ),
            )
          else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Im Zielbereich', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      pct(stats.inRange),
                      key: const Key('tirValue'),
                      style: theme.textTheme.displaySmall,
                    ),
                    const SizedBox(height: 12),
                    _RangeBar(stats: stats),
                    const SizedBox(height: 8),
                    Text(
                      'Unter ${s.unit.format(s.targetLow)}: ${pct(stats.below)} · '
                      'Über ${s.unit.format(s.targetHigh)}: ${pct(stats.above)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    label: 'Mittelwert',
                    value: '${s.unit.format(stats.mean!)} ${s.unit.label}',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Metric(
                    label: 'Geschätzter HbA1c (GMI)',
                    value: stats.count >= 14
                        ? '${stats.gmi!.toStringAsFixed(1).replaceAll('.', ',')} %'
                        : 'ab 14 Werten',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Metric(label: 'Anzahl Messungen', value: '${stats.count}'),
          ],
          if (s.gamification && _days == 7) ...[
            const SizedBox(height: 12),
            _WeekReview(current: stats, previous: c.previousWeekStats),
          ],
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: pro.isPro ? _exportPdf : () => openPaywall(context),
            icon: Icon(
              pro.isPro ? Icons.picture_as_pdf_outlined : Icons.lock_outline,
            ),
            label: const Text('Arztbericht als PDF teilen'),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(value, style: theme.textTheme.titleLarge),
          ],
        ),
      ),
    );
  }
}

class _RangeBar extends StatelessWidget {
  const _RangeBar({required this.stats});

  final GlucoseStats stats;

  @override
  Widget build(BuildContext context) {
    int flex(double v) => (v * 1000).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 14,
        child: Row(
          children: [
            if (stats.below > 0)
              Expanded(
                flex: flex(stats.below),
                child: Container(color: AppColors.low),
              ),
            if (stats.inRange > 0)
              Expanded(
                flex: flex(stats.inRange),
                child: Container(color: AppColors.inRange),
              ),
            if (stats.above > 0)
              Expanded(
                flex: flex(stats.above),
                child: Container(color: AppColors.high),
              ),
          ],
        ),
      ),
    );
  }
}

/// Wochenrückblick: hebt Fortschritt hervor, wertet Rückschritte nicht.
class _WeekReview extends StatelessWidget {
  const _WeekReview({required this.current, required this.previous});

  final GlucoseStats current;
  final GlucoseStats previous;

  @override
  Widget build(BuildContext context) {
    final String text;
    if (current.count == 0 || previous.count == 0) {
      text = 'Nächste Woche gibt es hier deinen ersten Wochenvergleich.';
    } else {
      final diff = ((current.inRange - previous.inRange) * 100).round();
      text = diff > 0
          ? 'Diese Woche $diff Prozentpunkte mehr Zeit im Zielbereich als letzte Woche. Stark!'
          : diff == 0
          ? 'Genauso viel Zeit im Zielbereich wie letzte Woche. Konstanz zählt.'
          : 'Diese Woche war schwieriger. Das ist normal, jede Woche ist anders.';
    }
    return Card(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: ListTile(
        leading: const Icon(Icons.emoji_events_outlined),
        title: const Text('Wochenrückblick'),
        subtitle: Text(text),
      ),
    );
  }
}
