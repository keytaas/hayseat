import 'dart:async';

import '../domain/models.dart';

/// Capa de transporte (Bluetooth real; en los tests se usa una simulada).
abstract class HeadphoneTransport {
  Stream<LinkState> get linkState;

  /// Batería de los audífonos (0-100) cuando el dispositivo la informa.
  Stream<int> get battery;

  /// Pide la batería. Si el dispositivo no responde, no pasa nada.
  Future<void> requestBattery();

  /// Dispositivos encontrados mientras dura el escaneo.
  Stream<List<DeviceInfo>> scan({Duration timeout = const Duration(seconds: 8)});

  Future<void> connect(DeviceInfo device);

  /// Reconecta a los audífonos guardados (sin que el usuario busque).
  Future<void> reconnect(String id);
  Future<void> disconnect();

  Future<void> setAncMode(AncMode mode);
  Future<void> setAncLevel(AncLevel level);

  /// Antiviento: opción que se activa encima del ANC.
  Future<void> setWindNoise(bool on);
  Future<void> setEqPreset(EqPreset preset);
  Future<void> setCustomEq(List<EqBand> bands);

  void dispose();
}
