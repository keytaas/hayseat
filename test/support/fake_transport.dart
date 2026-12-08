import 'dart:async';
import 'dart:math';

import 'package:hayseat/domain/models.dart';
import 'package:hayseat/device/s40_codec.dart';
import 'package:hayseat/device/headphone_transport.dart';

/// Audífonos simulados: responden con latencia y registran las tramas que
/// se enviarían al S40 real, para revisarlas sin el dispositivo.
class FakeTransport implements HeadphoneTransport {
  FakeTransport({this.latency = const Duration(milliseconds: 150), this.failRate = 0});

  final Duration latency;
  final double failRate;
  final _rand = Random();
  final _link = StreamController<LinkState>.broadcast();
  final _codec = S40Codec();
  bool _connected = false;

  /// Tramas que se habrían enviado, en hexadecimal.
  final List<String> sentFrames = [];

  @override
  Stream<LinkState> get linkState => _link.stream;

  final _battery = StreamController<int>.broadcast();
  @override
  Stream<int> get battery => _battery.stream;

  /// Batería que "informa" el audífono simulado (null = no responde).
  int? batteryLevel;

  @override
  Future<void> requestBattery() async {
    final b = batteryLevel;
    if (!_connected) return;
    if (b != null) _battery.add(b);
  }

  @override
  Stream<List<DeviceInfo>> scan({Duration timeout = const Duration(seconds: 8)}) async* {
    await Future<void>.delayed(latency);
    yield const [DeviceInfo(id: 'SIM-S40', name: 'Haylou S40 (simulado)')];
  }

  @override
  Future<void> connect(DeviceInfo device) async {
    _link.add(LinkState.connecting);
    await Future<void>.delayed(latency * 3);
    _connected = true;
    _link.add(LinkState.connected);
  }

  @override
  Future<void> reconnect(String id) => connect(DeviceInfo(id: id, name: 'Haylou S40 (simulado)'));

  /// Simula que el enlace se cae (para tests).
  void dropLink() {
    _connected = false;
    _link.add(LinkState.disconnected);
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    _link.add(LinkState.disconnected);
  }

  Future<void> _send(List<int> bytes) async {
    if (!_connected) throw StateError('No conectado');
    await Future<void>.delayed(latency);
    if (failRate > 0 && _rand.nextDouble() < failRate) {
      throw StateError('El dispositivo simulado rechazó el comando');
    }
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ').toUpperCase();
    sentFrames.add(hex);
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
