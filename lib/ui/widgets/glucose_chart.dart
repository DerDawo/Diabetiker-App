import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/entry.dart';
import '../../domain/glucose_unit.dart';
import '../theme.dart';

/// Blutzuckerverlauf mit hinterlegtem Zielbereich.
class GlucoseChart extends StatelessWidget {
  const GlucoseChart({
    super.key,
    required this.entries,
    required this.from,
    required this.to,
    required this.unit,
    required this.low,
    required this.high,
  });

  final List<Entry> entries;
  final DateTime from;
  final DateTime to;
  final GlucoseUnit unit;
  final double low;
  final double high;

  @override
  Widget build(BuildContext context) {
    final points =
        entries
            .where((e) => e.type == EntryType.glucose && e.value != null)
            .toList()
          ..sort((a, b) => a.time.compareTo(b.time));
    if (points.isEmpty) {
      return const SizedBox(
        height: 180,
        child: Center(child: Text('Noch keine Blutzuckerwerte')),
      );
    }
    double x(DateTime t) =>
        t.difference(from).inMinutes / Duration.minutesPerDay;
    final spots = [
      for (final e in points) FlSpot(x(e.time), unit.fromMgdl(e.value!)),
    ];
    final maxY = unit.fromMgdl(
      [
        300.0,
        ...points.map((e) => e.value! + 20),
      ].reduce((a, b) => a > b ? a : b),
    );
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 200,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: x(to),
          minY: 0,
          maxY: maxY,
          rangeAnnotations: RangeAnnotations(
            horizontalRangeAnnotations: [
              HorizontalRangeAnnotation(
                y1: unit.fromMgdl(low),
                y2: unit.fromMgdl(high),
                color: AppColors.inRange.withValues(alpha: 0.12),
              ),
            ],
          ),
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            bottomTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 36,
                interval: unit == GlucoseUnit.mgdl ? 100 : 5,
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: false,
              color: scheme.primary,
              barWidth: 2,
              dotData: FlDotData(
                show: spots.length < 60,
                getDotPainter: (spot, _, _, _) => FlDotCirclePainter(
                  radius: 3,
                  color: glucoseColor(unit.toMgdl(spot.y), low, high),
                  strokeWidth: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
