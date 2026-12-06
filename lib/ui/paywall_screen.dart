import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../purchase/pro_controller.dart';

Future<void> openPaywall(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const PaywallScreen()));

/// Pro-Freischaltung: Monats-, Jahresabo oder einmaliger Lifetime-Kauf,
/// abgewickelt ausschließlich über Google Play bzw. den App Store.
class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key});

  static const features = [
    (Icons.picture_as_pdf_outlined, 'Arztbericht als PDF'),
    (Icons.insights_outlined, 'Statistik über 30 und 90 Tage'),
    (Icons.repeat, 'Unbegrenzt viele Routinen'),
    (Icons.favorite_outline, 'Unterstützt die Weiterentwicklung'),
  ];

  @override
  Widget build(BuildContext context) {
    final pro = context.watch<ProController>();
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Pro')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (pro.isPro)
            Card(
              color: theme.colorScheme.primaryContainer,
              child: const ListTile(
                leading: Icon(Icons.check_circle_outline),
                title: Text('Pro ist aktiv'),
                subtitle: Text('Danke für deine Unterstützung!'),
              ),
            )
          else
            Text(
              'Mehr Überblick für dich und deinen Arzt',
              style: theme.textTheme.headlineSmall,
            ),
          const SizedBox(height: 16),
          for (final (icon, text) in features)
            ListTile(leading: Icon(icon), title: Text(text)),
          const SizedBox(height: 16),
          if (!pro.storeAvailable)
            const Text(
              'Der Store ist gerade nicht erreichbar. Bitte später erneut versuchen.',
              textAlign: TextAlign.center,
            )
          else if (!pro.isPro)
            for (final offer in pro.offers)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  child: ListTile(
                    title: Text(offer.title),
                    subtitle: Text(offer.hint),
                    trailing: FilledButton(
                      onPressed: () => pro.buy(offer),
                      child: Text(offer.price),
                    ),
                  ),
                ),
              ),
          if (pro.lastError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                pro.lastError!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: pro.restore,
            child: const Text('Käufe wiederherstellen'),
          ),
          const SizedBox(height: 8),
          Text(
            'Kein Account nötig. Abos verlängern sich automatisch und lassen '
            'sich jederzeit in Google Play bzw. im App Store kündigen.',
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
