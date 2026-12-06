import 'dart:async';

import 'package:flutter/foundation.dart';

import '../device/headphone_transport.dart';
import '../domain/models.dart';
import 'settings_store.dart';

/// Estado de la app. La UI escucha este ChangeNotifier.
///
/// Cada cambio que el S40 acepta se guarda en el teléfono y, si
/// [autoReapply] está activo, se reenvía cada vez que los audífonos se
/// reconectan. Es la solución al EQ que "se desconfigura" con la app oficial.
class HeadphoneController extends ChangeNotifier {
  HeadphoneController(this._transport, {SettingsStore? store})
      : _store = store ?? MemorySettingsStore() {
    _listen();
  }

  HeadphoneTransport _transport;
  final SettingsStore _store;
  StreamSubscription<LinkState>? _sub;

  LinkState link = LinkState.disconnected;
  List<DeviceInfo> devices = const [];
  bool scanning = false;
  AncMode ancMode = AncMode.off;
  AncLevel ancLevel = AncLevel.high;
  EqPreset eqPreset = EqPreset.defaultEq;
  List<EqBand> bands = defaultBands();
  bool autoReapply = true;
  String? lastDeviceId;
  String? error;

  HeadphoneTransport get transport => _transport;

  /// Carga los ajustes guardados. Llamar una vez al arrancar.
  Future<void> init() async {
    final s = await _store.load();
    ancMode = s.ancMode;
    ancLevel = s.ancLevel;
    eqPreset = s.eqPreset;
    autoReapply = s.autoReapply;
    lastDeviceId = s.lastDeviceId;
    final g = s.bandGains;
    if (g != null && g.length == bands.length) {
      bands = [for (var i = 0; i < g.length; i++) bands[i].copyWith(gain: g[i])];
    }
    notifyListeners();
  }

  void _listen() {
    _sub = _transport.linkState.listen((s) {
      final wasConnected = link == LinkState.connected;
      link = s;
      notifyListeners();
      if (s == LinkState.connected && !wasConnected && autoReapply) {
        reapplyAll();
      }
    });
  }

  /// Cambia entre simulado y real (desconecta el anterior).
  Future<void> useTransport(HeadphoneTransport t) async {
    await _transport.disconnect();
    await _sub?.cancel();
    _transport.dispose();
    _transport = t;
    devices = const [];
    link = LinkState.disconnected;
    _listen();
    notifyListeners();
  }

  Future<void> scan() async {
    scanning = true;
    devices = const [];
    notifyListeners();
    try {
      await for (final list in _transport.scan()) {
        devices = list;
        notifyListeners();
      }
    } catch (e) {
      error = 'Error al buscar: $e';
    }
    scanning = false;
    notifyListeners();
  }

  Future<void> connect(DeviceInfo d) async {
    if (await _run(() => _transport.connect(d))) {
      lastDeviceId = d.id;
      await _persist();
    }
  }

  Future<void> disconnect() => _run(_transport.disconnect);

  /// Reenvía ANC y EQ guardados al dispositivo.
  Future<void> reapplyAll() async {
    await _run(() async {
      await _transport.setAncMode(ancMode);
      if (ancMode == AncMode.anc) await _transport.setAncLevel(ancLevel);
      if (eqPreset == EqPreset.custom) {
        await _transport.setCustomEq(bands);
      } else {
        await _transport.setEqPreset(eqPreset);
      }
    });
  }

  Future<void> setAutoReapply(bool v) async {
    autoReapply = v;
    notifyListeners();
    await _persist();
  }

  Future<void> setAncMode(AncMode m) async {
    final prev = ancMode;
    ancMode = m;
    notifyListeners();
    if (await _run(() => _transport.setAncMode(m))) {
      await _persist();
    } else {
      ancMode = prev;
      notifyListeners();
    }
  }

  Future<void> setAncLevel(AncLevel l) async {
    final prev = ancLevel;
    ancLevel = l;
    notifyListeners();
    if (await _run(() => _transport.setAncLevel(l))) {
      await _persist();
    } else {
      ancLevel = prev;
      notifyListeners();
    }
  }

  Future<void> setEqPreset(EqPreset p) async {
    final prev = eqPreset;
    eqPreset = p;
    notifyListeners();
    final ok = p == EqPreset.custom
        ? await _run(() => _transport.setCustomEq(bands))
        : await _run(() => _transport.setEqPreset(p));
    if (ok) {
      await _persist();
    } else {
      eqPreset = prev;
      notifyListeners();
    }
  }

  /// Mueve un slider (solo local, se envía con [applyCustomEq]).
  void setBandGain(int index, double gain) {
    bands = [
      for (var i = 0; i < bands.length; i++)
        i == index ? bands[i].copyWith(gain: gain) : bands[i],
    ];
    notifyListeners();
  }

  void resetBands() {
    bands = defaultBands();
    notifyListeners();
  }

  Future<void> applyCustomEq() => setEqPreset(EqPreset.custom);

  void clearError() {
    error = null;
    notifyListeners();
  }

  Future<void> _persist() => _store.save(SavedSettings(
        lastDeviceId: lastDeviceId,
        ancMode: ancMode,
        ancLevel: ancLevel,
        eqPreset: eqPreset,
        bandGains: [for (final b in bands) b.gain],
        autoReapply: autoReapply,
      ));

  Future<bool> _run(Future<void> Function() f) async {
    try {
      await f();
      error = null;
      return true;
    } catch (e) {
      error = '$e';
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _transport.dispose();
    super.dispose();
  }
}
