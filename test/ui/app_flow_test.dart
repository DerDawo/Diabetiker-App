import 'package:diabetiker_app/app.dart';
import 'package:diabetiker_app/data/database.dart';
import 'package:diabetiker_app/data/repository.dart';
import 'package:diabetiker_app/data/settings_store.dart';
import 'package:diabetiker_app/meter/glucose_profile.dart';
import 'package:diabetiker_app/meter/meter_backend.dart';
import 'package:diabetiker_app/meter/meter_controller.dart';
import 'package:diabetiker_app/purchase/pro_controller.dart';
import 'package:diabetiker_app/state/diary_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeProController extends ProController {
  bool pro = false;
  int buys = 0;

  @override
  bool get isPro => pro;
  @override
  bool get storeAvailable => true;
  @override
  String? get lastError => null;
  @override
  List<ProOffer> get offers => const [
    ProOffer(
      id: ProductIds.yearly,
      title: 'Pro Jahr',
      price: '39,99 €',
      hint: '',
    ),
    ProOffer(
      id: ProductIds.lifetime,
      title: 'Pro Lifetime',
      price: '99,99 €',
      hint: '',
    ),
  ];
  @override
  Future<void> buy(ProOffer offer) async {
    buys++;
    pro = true;
    notifyListeners();
  }

  @override
  Future<void> restore() async {}
}

class FakeMeterBackend implements MeterBackend {
  List<GlucoseRecord> records = [];
  int downloads = 0;

  @override
  Stream<FoundMeter> scan() =>
      Stream.value(const FoundMeter(id: 'AA:BB', name: 'Accu-Chek Guide'));

  @override
  Future<void> stopScan() async {}

  @override
  Future<List<GlucoseRecord>> download(
    String deviceId, {
    int? afterSequence,
  }) async {
    downloads++;
    return records;
  }
}

void main() {
  sqfliteFfiInit();
  late Database db;
  late DiaryController diary;
  late FakeProController pro;
  late FakeMeterBackend meterBackend;
  late MeterController meter;

  setUp(() async {
    await initializeDateFormatting('de_DE');
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    db = await AppDatabase.open(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    diary = DiaryController(DiaryRepository(db), SettingsStore(prefs));
    await diary.load();
    pro = FakeProController();
    meterBackend = FakeMeterBackend();
    meter = MeterController(meterBackend, SettingsStore(prefs), diary);
  });

  tearDown(() => db.close());

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      DiabetikerApp(diary: diary, pro: pro, meter: meter),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Begrüßung, dann Blutzucker in wenigen Schritten eintragen', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('Dein Diabetes-Tagebuch'), findsOneWidget);

    await tester.tap(find.byKey(const Key('acceptDisclaimer')));
    await tester.pumpAndSettle();
    expect(find.text('Noch kein Blutzuckerwert'), findsOneWidget);

    await tester.tap(find.byKey(const Key('addEntry')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('valueField')), '123');
    await tester.tap(find.byKey(const Key('saveButton')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('currentValue')), findsOneWidget);
    expect(find.text('123'), findsWidgets);
    expect(find.text('Tag 1 deiner Serie'), findsOneWidget);
    expect(find.text('Blutzucker gespeichert'), findsOneWidget);
  });

  testWidgets('unplausibler Wert wird nicht gespeichert', (tester) async {
    await diary.updateSettings(
      diary.settings.copyWith(disclaimerAccepted: true),
    );
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('addEntry')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('valueField')), '5000');
    await tester.tap(find.byKey(const Key('saveButton')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Wert bitte zwischen'), findsOneWidget);
    expect(diary.entries, isEmpty);
  });

  testWidgets('Pro-Zeitraum öffnet Paywall, Kauf schaltet frei', (
    tester,
  ) async {
    await diary.updateSettings(
      diary.settings.copyWith(disclaimerAccepted: true),
    );
    await pumpApp(tester);

    await tester.tap(find.text('Statistik'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('90 T'));
    await tester.pumpAndSettle();

    expect(find.text('Pro Lifetime'), findsOneWidget);
    await tester.tap(find.text('99,99 €'));
    await tester.pumpAndSettle();
    expect(pro.buys, 1);
    expect(find.text('Pro ist aktiv'), findsOneWidget);
  });

  testWidgets(
    'Messgerät koppeln, Werte übernehmen, zweiter Abruf ohne Duplikate',
    (tester) async {
      await diary.updateSettings(
        diary.settings.copyWith(disclaimerAccepted: true),
      );
      final now = DateTime.now();
      meterBackend.records = [
        GlucoseRecord(
          sequence: 1,
          time: now.subtract(const Duration(hours: 2)),
          mgdl: 110,
          isControlSolution: false,
        ),
        GlucoseRecord(
          sequence: 2,
          time: now.subtract(const Duration(hours: 1)),
          mgdl: 95,
          isControlSolution: true,
        ),
        GlucoseRecord(
          sequence: 3,
          time: now.subtract(const Duration(minutes: 5)),
          mgdl: 142,
          isControlSolution: false,
        ),
      ];
      await pumpApp(tester);

      // Ohne gekoppeltes Gerät öffnet der Knopf die Einrichtung.
      await tester.tap(find.byKey(const Key('meterButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('meterScan')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accu-Chek Guide'));
      await tester.pumpAndSettle();

      expect(find.text('2 neue Werte übernommen.'), findsOneWidget);
      expect(diary.latestGlucose!.value, 142);
      expect(meter.meter!.name, 'Accu-Chek Guide');
      expect(meter.meter!.lastSequence, 3);

      // Zurück auf "Heute": ein Tipp holt erneut, ohne Duplikate.
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('meterButton')));
      await tester.pumpAndSettle();
      expect(meterBackend.downloads, 2);
      expect(find.text('Alles aktuell, keine neuen Werte.'), findsOneWidget);
      expect(
        diary.entries.where((e) => e.type.name == 'glucose'),
        hasLength(2),
      );
      // Timer der Suche beenden.
      await tester.pump(const Duration(seconds: 21));
    },
  );
}
