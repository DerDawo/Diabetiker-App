import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/diary_controller.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  static const _pages = [
    HomeScreen(),
    HistoryScreen(),
    StatsScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final accepted = context.select<DiaryController, bool>(
      (c) => c.settings.disclaimerAccepted,
    );
    if (!accepted) return const _Welcome();
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            label: 'Heute',
          ),
          NavigationDestination(icon: Icon(Icons.show_chart), label: 'Verlauf'),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            label: 'Statistik',
          ),
          NavigationDestination(icon: Icon(Icons.more_horiz), label: 'Mehr'),
        ],
      ),
    );
  }
}

/// Einmaliger Begrüßungsbildschirm mit Hinweis, dass die App kein
/// Medizinprodukt ist.
class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.read<DiaryController>();
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Icon(
                Icons.water_drop_outlined,
                size: 64,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 24),
              Text(
                'Dein Diabetes-Tagebuch',
                style: theme.textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              const Text(
                'Schnell eintragen, Muster erkennen, gut vorbereitet zum Arzt. '
                'Ohne Account: Deine Daten bleiben auf diesem Gerät.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Text(
                'Diese App ist kein Medizinprodukt und gibt keine '
                'Dosisempfehlungen. Therapieentscheidungen triffst du mit '
                'deinem Diabetes-Team.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const Spacer(),
              FilledButton(
                key: const Key('acceptDisclaimer'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: () => c.updateSettings(
                  c.settings.copyWith(disclaimerAccepted: true),
                ),
                child: const Text('Verstanden, los geht’s'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
