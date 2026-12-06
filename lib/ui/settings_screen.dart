import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/backup.dart';
import '../domain/glucose_unit.dart';
import '../purchase/pro_controller.dart';
import '../state/diary_controller.dart';
import 'meter_screen.dart';
import 'paywall_screen.dart';
import 'routines_screen.dart';
import 'share_helper.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<DiaryController>();
    final pro = context.watch<ProController>();
    final s = c.settings;
    final stamp = DateFormat('yyyy-MM-dd').format(c.now);
    return Scaffold(
      appBar: AppBar(title: const Text('Mehr')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.workspace_premium_outlined),
            title: Text(pro.isPro ? 'Pro ist aktiv' : 'Pro freischalten'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openPaywall(context),
          ),
          ListTile(
            leading: const Icon(Icons.bluetooth),
            title: const Text('Blutzuckermessgerät'),
            subtitle: const Text(
              'Werte per Bluetooth übernehmen, z. B. Accu-Chek',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openMeterScreen(context),
          ),
          ListTile(
            leading: const Icon(Icons.repeat),
            title: const Text('Routinen'),
            subtitle: const Text('Tägliche Tabletten oder Basal-Insulin'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const RoutinesScreen()),
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.straighten),
            title: const Text('Einheit'),
            trailing: SegmentedButton<GlucoseUnit>(
              segments: [
                for (final u in GlucoseUnit.values)
                  ButtonSegment(value: u, label: Text(u.label)),
              ],
              selected: {s.unit},
              onSelectionChanged: (sel) =>
                  c.updateSettings(s.copyWith(unit: sel.first)),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.track_changes),
            title: const Text('Zielbereich'),
            subtitle: Text(
              '${s.unit.format(s.targetLow)}–${s.unit.format(s.targetHigh)} ${s.unit.label}',
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: RangeSlider(
              min: 50,
              max: 250,
              divisions: 40,
              values: RangeValues(s.targetLow, s.targetHigh),
              labels: RangeLabels(
                s.unit.format(s.targetLow),
                s.unit.format(s.targetHigh),
              ),
              onChanged: (v) {
                if (v.end - v.start < 20) return;
                c.updateSettings(
                  s.copyWith(targetLow: v.start, targetHigh: v.end),
                );
              },
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.local_fire_department_outlined),
            title: const Text('Serien und Wochenrückblick'),
            subtitle: const Text('Kleine Motivation, jederzeit abschaltbar'),
            value: s.gamification,
            onChanged: (v) => c.updateSettings(s.copyWith(gamification: v)),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.table_chart_outlined),
            title: const Text('Als CSV exportieren'),
            onTap: () async {
              final all = await c.allEntries();
              await shareFile(
                'Diabetes-Tagebuch_$stamp.csv',
                utf8.encode(Backup.toCsv(all)),
                'text/csv',
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.save_alt),
            title: const Text('Sicherung erstellen'),
            subtitle: const Text(
              'Deine Daten liegen nur auf diesem Gerät. Eine Sicherung hilft beim Gerätewechsel.',
            ),
            onTap: () async {
              final all = await c.allEntries();
              await shareFile(
                'Diabetes-Sicherung_$stamp.json',
                utf8.encode(Backup.encode(all, c.routines)),
                'application/json',
              );
            },
          ),
          const Divider(),
          const ListTile(
            leading: Icon(Icons.lock_outline),
            title: Text('Datenschutz'),
            subtitle: Text(
              'Keine Accounts, kein Server, keine Werbung. Alle Daten bleiben '
              'auf deinem Gerät, bis du sie selbst teilst.',
            ),
          ),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Hinweis'),
            subtitle: Text(
              'Diese App ist ein Tagebuch und kein Medizinprodukt. Sie gibt '
              'keine Dosisempfehlungen. Therapieentscheidungen bitte mit '
              'deinem Diabetes-Team treffen.',
            ),
          ),
        ],
      ),
    );
  }
}
