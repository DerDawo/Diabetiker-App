import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/database.dart';
import 'data/repository.dart';
import 'data/settings_store.dart';
import 'meter/meter_backend.dart';
import 'meter/meter_controller.dart';
import 'purchase/pro_controller.dart';
import 'state/diary_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('de_DE');

  final prefs = await SharedPreferences.getInstance();
  final settingsStore = SettingsStore(prefs);
  final db = await AppDatabase.open();
  final diary = DiaryController(DiaryRepository(db), settingsStore);
  await diary.load();

  final pro = StoreProController(settingsStore);
  // Store-Abfrage nicht abwarten: Die App ist sofort nutzbar, auch offline.
  pro.init();

  final meter = MeterController(
    UniversalBleMeterBackend(),
    settingsStore,
    diary,
  );

  runApp(DiabetikerApp(diary: diary, pro: pro, meter: meter));
}
