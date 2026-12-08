import 'dart:async';
import 'dart:typed_data';

import 'package:universal_ble/universal_ble.dart';

import '../domain/models.dart';
import 'headphone_transport.dart';
import 's40_codec.dart';

/// Transporte BLE real para el S40 (iOS y Windows).
///
/// Servicios vistos con nRF Connect en un S40 real (2026-12-06):
/// - CF00: CF05 (write sin respuesta), CF06 (notify) -> canal de control.
/// - AE00: AE01/AE02 -> canal de ACTUALIZACIÓN DE FIRMWARE.
///   NUNCA escribir en AE01: podría dañar los audífonos.
/// VERIFICADO (2026-12-06, iPhone + S40 real): las tramas AA BB CC C0 ... DD EE FF
/// escritas en CF05 cambian ANC y EQ. CF06 no devuelve respuesta.
class BleTransport implements HeadphoneTransport {
  BleTransport({this.channel = S40BleChannel.cf00});

  final S40BleChannel channel;

  final _link = StreamController<LinkState>.broadcast();
  final _codec = S40Codec();
  final _found = <String, BleDevice>{};
  final _rx = <int>[];
  final _battery = StreamController<int>.broadcast();
  BleDevice? _device;
  BleCharacteristic? _write;
  StreamSubscription<bool>? _connSub;
  StreamSubscription<Uint8List>? _notifySub;
  StreamSubscription<Uint8List>? _batterySub;

  @override
  Stream<LinkState> get linkState => _link.stream;

  @override
  Stream<int> get battery => _battery.stream;

  @override
  Future<void> requestBattery() async {
    try {
      await _send(S40Codec.getBattery(sn: _codec.nextSn()));
    } catch (_) {}
  }

  @override
  Stream<List<DeviceInfo>> scan({Duration timeout = const Duration(seconds: 8)}) {
    final out = StreamController<List<DeviceInfo>>();
    _found.clear();
    void emit() => out.add([
          for (final e in _found.values) DeviceInfo(id: e.deviceId, name: _label(e)),
        ]);

    // Los audífonos ya emparejados en Ajustes de iOS no aparecen en el
    // escaneo: se piden al sistema por sus servicios.
    UniversalBle.getSystemDevices(withServices: [S40BleChannel.cf00.service]).then((list) {
      for (final d in list) {
        _found[d.deviceId] = d;
      }
      if (list.isNotEmpty && !out.isClosed) emit();
    }).catchError((Object _) {});

    final sub = UniversalBle.scanStream.listen((d) {
      if (!isS40Advertisement(d)) return;
      _found[d.deviceId] = d;
      emit();
    });
    UniversalBle.startScan(
      scanFilter: ScanFilter(
        withManufacturerData: [ManufacturerDataFilter(companyIdentifier: kS40CompanyId)],
      ),
    );
    Future<void>.delayed(timeout).then((_) async {
      await UniversalBle.stopScan();
      await sub.cancel();
      await out.close();
    });
    return out.stream;
  }

  @override
  Future<void> connect(DeviceInfo info) async {
    // Si no viene del escaneo (p. ej. reconexión con el id guardado).
    final device = _found[info.id] ?? BleDevice(deviceId: info.id, name: info.name);
    await _connSub?.cancel();
    await _notifySub?.cancel();
    _write = null;
    _link.add(LinkState.connecting);
    _device = device;
    // Solo se avisa "conectado" cuando ya se puede escribir en CF05; antes se
    // avisaba al abrir el enlace y el reenvío del EQ fallaba en silencio.
    _connSub = device.connectionStream.listen((c) async {
      if (!c) {
        _write = null;
        _link.add(LinkState.disconnected);
        return;
      }
      try {
        await _setup(device);
        _link.add(LinkState.connected);
      } catch (_) {
        _link.add(LinkState.disconnected);
      }
    });
    // autoConnect + modo bluetooth-central: iOS reconecta y despierta la app
    // en segundo plano, y así se pueden reaplicar los ajustes guardados.
    await device.connect(autoConnect: true);
    await _setup(device);
    _link.add(LinkState.connected);
  }

  Future<void>? _setupFuture;

  /// Descubre servicios y prepara CF05 (también tras cada reconexión).
  Future<void> _setup(BleDevice device) {
    return _setupFuture ??= () async {
      try {
        await device.discoverServices();
        _write = await device.getCharacteristic(channel.write, service: channel.service);
        // Respuestas por CF06 (p. ej. la batería). Si falla, el control sigue.
        try {
          await _notifySub?.cancel();
          final notify = await device.getCharacteristic(channel.notify, service: channel.service);
          _notifySub = notify.onValueReceived.listen(_onData);
          await notify.notifications.subscribe();
        } catch (_) {}
        await _subscribeBatteryService(device);
      } finally {
        _setupFuture = null;
      }
    }();
  }

  @override
  Future<void> reconnect(String id) async {
    BleDevice? found;
    // 1) Audífonos ya conectados al iPhone (no se anuncian mientras tanto).
    try {
      final sys = await UniversalBle.getSystemDevices(withServices: [channel.service]);
      for (final d in sys) {
        if (d.deviceId == id) found = d;
      }
      if (found == null && sys.isNotEmpty) found = sys.first;
    } catch (_) {}
    // 2) Escaneo corto por su anuncio de fabricante.
    if (found == null) {
      try {
        UniversalBle.startScan(
          scanFilter: ScanFilter(
            withManufacturerData: [ManufacturerDataFilter(companyIdentifier: kS40CompanyId)],
          ),
        );
        found = await UniversalBle.scanStream
            .firstWhere(isS40Advertisement)
            .timeout(const Duration(seconds: 6));
      } catch (_) {
      } finally {
        await UniversalBle.stopScan();
      }
    }
    // 3) Último recurso: el id guardado tal cual.
    found ??= BleDevice(deviceId: id, name: 'Haylou S40');
    _found[found.deviceId] = found;
    await connect(DeviceInfo(id: found.deviceId, name: _label(found)));
  }

  /// Servicio estándar de batería (0x180F), si los audífonos lo ofrecen.
  Future<void> _subscribeBatteryService(BleDevice device) async {
    try {
      await _batterySub?.cancel();
      final c = await device.getCharacteristic(kBatteryLevelChar, service: kBatteryService);
      _batterySub = c.onValueReceived.listen((v) {
        if (v.isNotEmpty && v.first <= 100) _battery.add(v.first);
      });
      try {
        await c.notifications.subscribe();
      } catch (_) {}
      final v = await c.read();
      if (v.isNotEmpty && v.first <= 100) _battery.add(v.first);
    } catch (_) {}
  }

  void _onData(Uint8List bytes) {
    _rx.addAll(bytes);
    if (_rx.length > 512) _rx.clear();
    for (final f in S40Codec.parse(_rx)) {
      final b = S40Codec.parseBattery(f);
      if (b != null) _battery.add(b);
    }
  }

  @override
  Future<void> disconnect() async {
    await _notifySub?.cancel();
    await _batterySub?.cancel();
    await _connSub?.cancel();
    await _device?.disconnect();
    _device = null;
    _write = null;
    _link.add(LinkState.disconnected);
  }

  Future<void> _send(Uint8List bytes) async {
    final w = _write;
    if (w == null) throw StateError('No conectado');
    await w.write(bytes, withResponse: false);
  }

  @override
  Future<void> setAncMode(AncMode mode) => _send(S40Codec.setAncMode(mode, sn: _codec.nextSn()));

  @override
  Future<void> setAncLevel(AncLevel level) =>
      _send(S40Codec.setAncLevel(level, sn: _codec.nextSn()));

  @override
  Future<void> setWindNoise(bool on) => _send(S40Codec.setWindNoise(on, sn: _codec.nextSn()));

  @override
  Future<void> setEqPreset(EqPreset preset) =>
      _send(S40Codec.setEqPreset(preset, sn: _codec.nextSn()));

  @override
  Future<void> setCustomEq(List<EqBand> bands) async {
    await _send(S40Codec.setCustomEq(bands, sn: _codec.nextSn()));
    await setEqPreset(EqPreset.custom);
  }

  @override
  void dispose() {
    _link.close();
    _battery.close();
  }
}

/// El S40 se anuncia sin nombre, con manufacturer data de la compañía 0x534C
/// y el byte de modelo 0x22. [SUPOSICIÓN] posición exacta del byte sin
/// confirmar: se acepta si aparece en la carga útil.
const int kS40CompanyId = 0x534C;

const String kBatteryService = '0000180f-0000-1000-8000-00805f9b34fb';
const String kBatteryLevelChar = '00002a19-0000-1000-8000-00805f9b34fb';
const int kS40ModelByte = 0x22;

bool isS40Advertisement(BleDevice d) {
  for (final m in d.manufacturerDataList) {
    if (m.companyId == kS40CompanyId && m.payload.contains(kS40ModelByte)) return true;
  }
  final name = d.name ?? '';
  return name.toLowerCase().contains('haylou') || name.contains('S40');
}

String _label(BleDevice d) {
  final n = d.name;
  return (n == null || n.isEmpty) ? 'Haylou S40 (${d.deviceId})' : n;
}

/// Canal GATT de control del S40. AE00 (firmware) se excluye a propósito.
enum S40BleChannel {
  cf00('0000cf00-0000-1000-8000-00805f9b34fb', '0000cf05-0000-1000-8000-00805f9b34fb',
      '0000cf06-0000-1000-8000-00805f9b34fb');

  const S40BleChannel(this.service, this.write, this.notify);
  final String service;
  final String write;
  final String notify;
}
