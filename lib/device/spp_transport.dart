import 'dart:async';
import 'dart:typed_data';

import 'package:hayseat_shared/hayseat_shared.dart';

import '../domain/models.dart';
import 'headphone_transport.dart';
import 's40_codec.dart';

/// Transporte Android: Bluetooth clásico SPP/RFCOMM (UUID 0000FD3D), el mismo
/// que usa la app oficial Haylou Sound en Android. Las tramas son idénticas a
/// las que en iOS se escriben por BLE en CF05.
///
/// Solo trabaja con audífonos ya emparejados en Ajustes → Bluetooth, así que
/// no escanea y no necesita el permiso de ubicación.
class SppTransport implements HeadphoneTransport {
  SppTransport() {
    _events = HaySeatSpp.events.listen(_onEvent, onError: (Object _) {});
  }

  final _link = StreamController<LinkState>.broadcast();
  final _codec = S40Codec();
  final _rx = <int>[];
  final _battery = StreamController<int>.broadcast();
  late final StreamSubscription<Map<String, Object?>> _events;
  String? _id;
  bool _connected = false;
  bool _connecting = false;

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

  void _onEvent(Map<String, Object?> e) {
    final id = e['id'] as String?;
    switch (e['event']) {
      case 'connected':
        _connected = true;
        _link.add(LinkState.connected);
      case 'disconnected':
        if (_connected) {
          _connected = false;
          _link.add(LinkState.disconnected);
        }
      case 'data':
        final bytes = e['bytes'];
        if (bytes is List<int>) {
          _rx.addAll(bytes);
          if (_rx.length > 512) _rx.clear();
          for (final f in S40Codec.parse(_rx)) {
            final b = S40Codec.parseBattery(f);
            if (b != null) _battery.add(b);
          }
        }
      case 'acl':
        // Los audífonos acaban de conectarse al teléfono: abrir el canal para
        // que se reaplique el EQ guardado.
        if (!_connected && !_connecting && id != null && id == _id) {
          Future<void>.delayed(
              const Duration(seconds: 2), () => reconnect(id).catchError((Object _) {}));
        }
    }
  }

  @override
  Stream<List<DeviceInfo>> scan({Duration timeout = const Duration(seconds: 8)}) async* {
    if (!await HaySeatSpp.ensurePermission()) {
      throw StateError('Permita "Dispositivos cercanos" para usar los audífonos');
    }
    final list = await HaySeatSpp.bonded();
    final haylou = list.where((m) => m['haylou'] == true).toList();
    // Si ninguno se llama Haylou/S40, se muestran todos los emparejados.
    yield [
      for (final m in haylou.isNotEmpty ? haylou : list)
        DeviceInfo(id: m['id']! as String, name: (m['name'] as String?) ?? 'Haylou S40'),
    ];
  }

  @override
  Future<void> connect(DeviceInfo device) async {
    if (!await HaySeatSpp.ensurePermission()) {
      _link.add(LinkState.disconnected);
      throw StateError('Sin permiso de Bluetooth');
    }
    _id = device.id;
    _connecting = true;
    _link.add(LinkState.connecting);
    try {
      await HaySeatSpp.connect(device.id);
      _connected = true;
      _link.add(LinkState.connected);
    } catch (e) {
      _connected = false;
      _link.add(LinkState.disconnected);
      rethrow;
    } finally {
      _connecting = false;
    }
  }

  @override
  Future<void> reconnect(String id) async {
    if (_connecting || _connected) return;
    await connect(DeviceInfo(id: id, name: 'Haylou S40'));
  }

  @override
  Future<void> disconnect() async {
    _id = null;
    _connected = false;
    await HaySeatSpp.disconnect();
    _link.add(LinkState.disconnected);
  }

  Future<void> _send(Uint8List bytes) {
    if (!_connected) throw StateError('No conectado');
    return HaySeatSpp.write(bytes);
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
    _events.cancel();
    _link.close();
    _battery.close();
  }
}
