import 'dart:async';

import '../domain/models.dart';

/// Capa de transporte intercambiable: simulada o Bluetooth real.
abstract class HeadphoneTransport {
  Stream<LinkState> get linkState;

  /// Dispositivos encontrados mientras dura el escaneo.
  Stream<List<DeviceInfo>> scan({Duration timeout = const Duration(seconds: 8)});

  Future<void> connect(DeviceInfo device);
  Future<void> disconnect();

  Future<void> setAncMode(AncMode mode);
  Future<void> setAncLevel(AncLevel level);
  Future<void> setEqPreset(EqPreset preset);
  Future<void> setCustomEq(List<EqBand> bands);

  void dispose();
}
