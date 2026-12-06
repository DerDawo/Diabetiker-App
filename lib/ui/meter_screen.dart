import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../meter/meter_controller.dart';
import 'format.dart';

Future<void> openMeterScreen(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const MeterScreen()));

/// Blutzuckermessgerät per Bluetooth koppeln und Werte übernehmen.
class MeterScreen extends StatelessWidget {
  const MeterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final m = context.watch<MeterController>();
    final theme = Theme.of(context);
    final saved = m.meter;
    return Scaffold(
      appBar: AppBar(title: const Text('Blutzuckermessgerät')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (saved != null) ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.bluetooth_connected),
                title: Text(saved.name),
                subtitle: Text(
                  saved.lastSync == null
                      ? 'Noch nicht synchronisiert'
                      : 'Zuletzt: ${formatDay(saved.lastSync!)}, ${formatTime(saved.lastSync!)}',
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('meterSync'),
              onPressed: m.busy ? null : () => m.sync(),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              icon: const Icon(Icons.sync),
              label: const Text('Werte jetzt übernehmen'),
            ),
            const SizedBox(height: 8),
            Text(
              'Messgerät einschalten und neben das Handy legen.',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ] else ...[
            Text(
              'So verbindest du dein Messgerät',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            const _Step(1, 'Bluetooth am Handy einschalten.'),
            const _Step(
              2,
              'Am Messgerät den Kopplungsmodus starten (Accu-Chek: Einstellungen → Funk/Bluetooth → Koppeln). Das Gerät zeigt dann eine PIN.',
            ),
            const _Step(
              3,
              'Hier auf „Suchen“ tippen, dein Gerät auswählen und die PIN eingeben, wenn das Handy danach fragt.',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('meterScan'),
              onPressed: m.busy ? null : m.startScan,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              icon: const Icon(Icons.bluetooth_searching),
              label: Text(
                m.phase == MeterPhase.scanning ? 'Suche läuft …' : 'Suchen',
              ),
            ),
          ],
          if (m.busy) ...[
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(
              m.phase == MeterPhase.syncing
                  ? 'Verbinde und lade Werte … Beim ersten Mal ggf. PIN eingeben.'
                  : 'Suche nach Messgeräten …',
              textAlign: TextAlign.center,
            ),
          ],
          if (m.message != null) ...[
            const SizedBox(height: 16),
            Card(
              color: m.phase == MeterPhase.error
                  ? theme.colorScheme.errorContainer
                  : theme.colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(m.message!, key: const Key('meterMessage')),
              ),
            ),
          ],
          if (saved == null && m.found.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Gefundene Geräte', style: theme.textTheme.titleMedium),
            for (final d in m.found)
              ListTile(
                leading: const Icon(Icons.bluetooth),
                title: Text(d.name),
                trailing: const Icon(Icons.chevron_right),
                onTap: m.busy && m.phase != MeterPhase.scanning
                    ? null
                    : () => m.sync(d),
              ),
          ],
          if (saved != null) ...[
            const SizedBox(height: 32),
            TextButton(
              onPressed: m.busy ? null : m.forget,
              child: const Text('Anderes Messgerät verbinden'),
            ),
          ],
          const SizedBox(height: 24),
          Text(
            'Unterstützt werden Messgeräte mit dem Bluetooth-Standard für '
            'Blutzucker, z. B. Accu-Chek Guide und Instant, Contour Next One '
            'oder OneTouch Verio Reflect. Sensoren wie FreeStyle Libre oder '
            'Dexcom nutzen eigene Verfahren und werden hier nicht unterstützt. '
            'Die Werte bleiben auf deinem Handy.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.text);

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: CircleAvatar(radius: 14, child: Text('$number')),
    title: Text(text),
  );
}
