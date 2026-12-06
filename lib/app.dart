import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'meter/meter_controller.dart';
import 'purchase/pro_controller.dart';
import 'state/diary_controller.dart';
import 'ui/app_shell.dart';
import 'ui/theme.dart';

class DiabetikerApp extends StatelessWidget {
  const DiabetikerApp({
    super.key,
    required this.diary,
    required this.pro,
    required this.meter,
  });

  final DiaryController diary;
  final ProController pro;
  final MeterController meter;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: diary),
        ChangeNotifierProvider<ProController>.value(value: pro),
        ChangeNotifierProvider.value(value: meter),
      ],
      child: MaterialApp(
        title: 'Diabetes-Tagebuch',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        locale: const Locale('de', 'DE'),
        supportedLocales: const [Locale('de', 'DE')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const AppShell(),
      ),
    );
  }
}
