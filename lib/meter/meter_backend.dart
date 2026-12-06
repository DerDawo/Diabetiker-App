import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:universal_ble/universal_ble.dart';

import 'glucose_profile.dart';

class FoundMeter {
  const FoundMeter({required this.id, required this.name});

  final String id;
  final String name;
}

/// Zugriff auf Bluetooth-Messgeräte. Abstrakt, damit Oberfläche und
/// Ablauf ohne echtes Bluetooth testbar sind.
abstract class MeterBackend {
  /// Startet die Suche nach Geräten mit Glucose Service.
  Stream<FoundMeter> scan();
  Future<void> stopScan();

  /// Verbindet, koppelt bei Bedarf und lädt gespeicherte Werte.
  Future<List<GlucoseRecord>> download(String deviceId, {int? afterSequence});
}

/// Umsetzung mit `universal_ble` (BSD-3-Lizenz).
class UniversalBleMeterBackend implements MeterBackend {
  static final _service = BleUuidParser.string(GlucoseUuids.service);
  static final _measurement = BleUuidParser.string(GlucoseUuids.measurement);
  static final _context = BleUuidParser.string(GlucoseUuids.context);
  static final _racp = BleUuidParser.string(GlucoseUuids.racp);

  @override
  Stream<FoundMeter> scan() async* {
    final state = await UniversalBle.getBluetoothAvailabilityState();
    if (state == AvailabilityState.poweredOff) {
      throw const MeterException('Bitte Bluetooth einschalten.');
    }
    if (state == AvailabilityState.unauthorized) {
      throw const MeterException(
        'Bitte der App den Zugriff auf Bluetooth erlauben.',
      );
    }
    if (state == AvailabilityState.unsupported) {
      throw const MeterException('Dieses Gerät unterstützt kein Bluetooth LE.');
    }
    await UniversalBle.requestPermissions(withAndroidFineLocation: false);
    final seen = <String>{};
    final controller = StreamController<FoundMeter>();
    final sub = UniversalBle.scanStream.listen((d) {
      if (seen.add(d.deviceId)) {
        controller.add(
          FoundMeter(
            id: d.deviceId,
            name: (d.name?.isNotEmpty ?? false)
                ? d.name!
                : 'Unbekanntes Messgerät',
          ),
        );
      }
    });
    controller.onCancel = () async {
      await sub.cancel();
      await UniversalBle.stopScan();
    };
    await UniversalBle.startScan(
      scanFilter: ScanFilter(withServices: [GlucoseUuids.service]),
    );
    yield* controller.stream;
  }

  @override
  Future<void> stopScan() => UniversalBle.stopScan();

  @override
  Future<List<GlucoseRecord>> download(
    String deviceId, {
    int? afterSequence,
  }) async {
    await UniversalBle.connect(deviceId, timeout: const Duration(seconds: 20));
    try {
      // Accu-Chek & Co. verlangen eine Kopplung (PIN auf dem Display).
      // Android startet sie hier ausdrücklich; iOS fragt automatisch beim
      // ersten Zugriff auf eine geschützte Characteristic.
      if (Platform.isAndroid && await UniversalBle.isPaired(deviceId) != true) {
        await UniversalBle.pair(deviceId);
      }
      final services = await UniversalBle.discoverServices(deviceId);
      final glucose = services.where((s) => s.uuid == _service).firstOrNull;
      if (glucose == null) {
        throw const MeterException(
          'Dieses Gerät bietet keine Blutzuckerwerte per Bluetooth an.',
        );
      }
      final hasContext = glucose.characteristics.any((c) => c.uuid == _context);

      final link = _BleLink(deviceId, _service, _measurement, _racp);
      await UniversalBle.subscribeNotifications(
        deviceId,
        _service,
        _measurement,
      );
      // Manche Geräte senden erst, wenn auch der Kontext abonniert ist.
      if (hasContext) {
        await UniversalBle.subscribeNotifications(deviceId, _service, _context);
      }
      await UniversalBle.subscribeIndications(deviceId, _service, _racp);
      return await downloadRecords(link, afterSequence: afterSequence);
    } finally {
      await UniversalBle.disconnect(deviceId);
    }
  }
}

class _BleLink implements GlucoseMeterLink {
  _BleLink(this.deviceId, this.service, this.measurement, this.racp);

  final String deviceId;
  final String service;
  final String measurement;
  final String racp;

  @override
  Stream<Uint8List> get measurements => UniversalBle.characteristicValueStream(
    deviceId,
    measurement,
    serviceId: service,
  );

  @override
  Stream<Uint8List> get racpResponses => UniversalBle.characteristicValueStream(
    deviceId,
    racp,
    serviceId: service,
  );

  @override
  Future<void> writeRacp(List<int> command) =>
      UniversalBle.write(deviceId, service, racp, Uint8List.fromList(command));
}
