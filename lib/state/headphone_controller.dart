import 'dart:async';

import 'package:flutter/foundation.dart';

import '../device/headphone_transport.dart';
import '../domain/models.dart';
import 'settings_store.dart';
import 'shared_bridge.dart';

/// Estado de la app. La UI escucha este ChangeNotifier.
///
/// Cada cambio que el S40 acepta se guarda en el teléfono y, si
/// [autoReapply] está activo, se reenvía cada vez que los audífonos se
/// reconectan. Es la solución al EQ que "se desconfigura" con la app oficial.
class HeadphoneController extends ChangeNotifier {
  HeadphoneController(this._transport, {SettingsStore? store, SharedBridge? shared})
      : _store = store ?? MemorySettingsStore(),
        _shared = shared ?? NoopSharedBridge() {
    _listen();
  }

  final HeadphoneTransport _transport;
  final SettingsStore _store;
  final SharedBridge _shared;

  Timer? _eqTimer;

  /// Cada cuánto se reenvía el EQ mientras hay conexión, por si el
  /// audífono lo pierde (p. ej. al pausar la música).
  static const eqRefresh = Duration(minutes: 2);
  StreamSubscription<LinkState>? _sub;
  StreamSubscription<int>? _batSub;
  Timer? _batteryTimer;

  /// Cada cuánto se vuelve a pedir la batería.
  static const batteryRefresh = Duration(minutes: 5);

  /// Batería de los audífonos (0-100); null si no se conoce.
  int? battery;

  LinkState link = LinkState.disconnected;
  List<DeviceInfo> devices = const [];
  bool scanning = false;
  AncMode ancMode = AncMode.off;
  AncLevel ancLevel = AncLevel.high;
  EqPreset eqPreset = EqPreset.defaultEq;
  List<EqBand> bands = defaultBands();
  bool autoReapply = true;
  String? lastDeviceId;
  List<CustomPreset> customPresets = const [];

  /// Preset personalizado activo (null = EQ personalizado sin guardar).
  String? activeCustomId;
  bool keepEqAlive = true;

  /// Antiviento (solo tiene efecto con el ANC activo).
  bool windNoise = false;
  String? error;

  /// Id común con el widget: `f:<código>` de fábrica, `c:<id>` personalizado.
  String get activePresetId =>
      eqPreset == EqPreset.custom ? 'c:${activeCustomId ?? ''}' : 'f:${eqPreset.code}';

  HeadphoneTransport get transport => _transport;

  /// Carga los ajustes guardados. Llamar una vez al arrancar.
  Future<void> init() async {
    final s = await _store.load();
    ancMode = s.ancMode;
    ancLevel = s.ancLevel;
    eqPreset = s.eqPreset;
    autoReapply = s.autoReapply;
    lastDeviceId = s.lastDeviceId;
    customPresets = [
      for (final p in s.customPresets)
        CustomPreset(id: p.id, name: p.name, gains: migrateGains(p.gains)),
    ];
    activeCustomId = s.activeCustomId;
    keepEqAlive = s.keepEqAlive;
    windNoise = s.windNoise;
    final g = s.bandGains;
    if (g != null) _setGains(migrateGains(g));
    await pullShared();
    await _pushShared();
    _shared.onAudioStarted(reapplyEq);
    await _shared.setKeepAlive(keepEqAlive);
    notifyListeners();
    await autoConnect();
  }

  /// Reconecta a los audífonos guardados, sin buscar a mano.
  Future<void> autoConnect() async {
    final id = lastDeviceId;
    if (id == null || link != LinkState.disconnected) return;
    try {
      await _transport.reconnect(id);
    } catch (_) {
      // Sin audífonos cerca: no es un error para mostrar.
    }
  }

  /// Al volver a la app: recoger cambios del widget, reconectar y reenviar EQ.
  Future<void> onResume() async {
    await pullShared();
    if (link == LinkState.disconnected) {
      await autoConnect();
    } else {
      await reapplyEq();
    }
  }

  Future<void> setKeepEqAlive(bool v) async {
    keepEqAlive = v;
    notifyListeners();
    await _shared.setKeepAlive(v);
    await _persist();
  }

  /// Pausa breve tras un cambio de ANC antes de reenviar el EQ, para que el
  /// audífono termine de cambiar de modo.
  static Duration ancSettle = const Duration(milliseconds: 400);

  Future<void> _reapplyEqAfterAnc() async {
    await Future<void>.delayed(ancSettle);
    await reapplyEq();
  }

  /// Reenvía solo el EQ (sin ANC, que hace sonar un aviso).
  Future<void> reapplyEq() async {
    if (link != LinkState.connected) return;
    try {
      if (eqPreset == EqPreset.custom) {
        await _transport.setCustomEq(bands);
      } else {
        await _transport.setEqPreset(eqPreset);
      }
    } catch (_) {}
  }

  void _setGains(List<double> g) {
    if (g.length != bands.length) return;
    bands = [for (var i = 0; i < g.length; i++) bands[i].copyWith(gain: g[i])];
  }

  /// Recoge lo que el widget o el Centro de control cambiaron mientras la
  /// app estaba cerrada, para que reaplicar al reconectar no lo deshaga.
  Future<void> pullShared() async {
    final m = await _shared.pull();
    var changed = false;
    final anc = m['ancMode'];
    if (anc is int) {
      final mode = AncMode.values.where((a) => a.code == anc);
      if (mode.isNotEmpty && mode.first != ancMode) {
        ancMode = mode.first;
        changed = true;
      }
    }
    final id = m['eqPresetId'];
    if (id is String && id != activePresetId) {
      if (id.startsWith('c:')) {
        final p = customPresets.where((c) => c.id == id.substring(2));
        if (p.isNotEmpty) {
          eqPreset = EqPreset.custom;
          activeCustomId = p.first.id;
          _setGains(p.first.gains);
          changed = true;
        }
      } else if (id.startsWith('f:')) {
        final code = int.tryParse(id.substring(2));
        final p = EqPreset.values.where((e) => e.code == code && e != EqPreset.custom);
        if (p.isNotEmpty) {
          eqPreset = p.first;
          changed = true;
        }
      }
    }
    if (changed) {
      await _store.save(_snapshot());
      notifyListeners();
    }
  }

  Future<void> _pushShared() => _shared.push({
        'ancMode': ancMode.code,
        'eqPresetId': activePresetId,
        'customPresets': encodePresets(customPresets),
        'lastDeviceId': lastDeviceId,
      });

  /// Guarda las bandas actuales como preset con nombre y lo aplica.
  Future<void> saveCustomPreset(String name) async {
    final p = CustomPreset(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim().isEmpty ? 'Mi EQ ${customPresets.length + 1}' : name.trim(),
      gains: [for (final b in bands) b.gain],
    );
    customPresets = [...customPresets, p];
    activeCustomId = p.id;
    notifyListeners();
    await _persist();
    if (link == LinkState.connected) await setEqPreset(EqPreset.custom, customId: p.id);
  }

  Future<void> selectCustomPreset(String id) async {
    final p = customPresets.where((c) => c.id == id);
    if (p.isEmpty) return;
    _setGains(p.first.gains);
    await setEqPreset(EqPreset.custom, customId: id);
  }

  Future<void> deleteCustomPreset(String id) async {
    customPresets = [
      for (final c in customPresets)
        if (c.id != id) c
    ];
    if (activeCustomId == id) activeCustomId = null;
    notifyListeners();
    await _persist();
  }

  void _listen() {
    _sub = _transport.linkState.listen((s) {
      final wasConnected = link == LinkState.connected;
      link = s;
      notifyListeners();
      if (s == LinkState.connected && !wasConnected) {
        if (autoReapply) reapplyAll();
        _eqTimer?.cancel();
        if (autoReapply) _eqTimer = Timer.periodic(eqRefresh, (_) => reapplyEq());
        _transport.requestBattery();
        _batteryTimer?.cancel();
        _batteryTimer = Timer.periodic(batteryRefresh, (_) => _transport.requestBattery());
      } else if (s != LinkState.connected) {
        _eqTimer?.cancel();
        _batteryTimer?.cancel();
        if (battery != null) {
          battery = null;
          notifyListeners();
        }
      }
    });
    _batSub = _transport.battery.listen((b) {
      if (b == battery) return;
      battery = b;
      notifyListeners();
      _shared.push({'battery': b, 'batteryAt': DateTime.now().millisecondsSinceEpoch ~/ 1000});
    });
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
      if (ancMode == AncMode.anc && windNoise) await _transport.setWindNoise(true);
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
    if (await _run(() async {
      await _transport.setAncMode(m);
      if (m == AncMode.anc && windNoise) await _transport.setWindNoise(true);
    })) {
      await _persist();
      // Cambiar el modo ANC hace que el S40 quite el EQ: se vuelve a enviar.
      await _reapplyEqAfterAnc();
    } else {
      ancMode = prev;
      notifyListeners();
    }
  }

  Future<void> setWindNoise(bool v) async {
    final prev = windNoise;
    windNoise = v;
    notifyListeners();
    if (await _run(() => _transport.setWindNoise(v))) {
      await _persist();
      await _reapplyEqAfterAnc();
    } else {
      windNoise = prev;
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

  Future<void> setEqPreset(EqPreset p, {String? customId}) async {
    final prev = eqPreset;
    final prevCustom = activeCustomId;
    eqPreset = p;
    if (p == EqPreset.custom) activeCustomId = customId;
    notifyListeners();
    final ok = p == EqPreset.custom
        ? await _run(() => _transport.setCustomEq(bands))
        : await _run(() => _transport.setEqPreset(p));
    if (ok) {
      await _persist();
    } else {
      eqPreset = prev;
      activeCustomId = prevCustom;
      notifyListeners();
    }
  }

  /// Mueve un slider (solo local, se envía con [applyCustomEq]).
  void setBandGain(int index, double gain) {
    bands = [
      for (var i = 0; i < bands.length; i++) i == index ? bands[i].copyWith(gain: gain) : bands[i],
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

  SavedSettings _snapshot() => SavedSettings(
        lastDeviceId: lastDeviceId,
        ancMode: ancMode,
        ancLevel: ancLevel,
        eqPreset: eqPreset,
        bandGains: [for (final b in bands) b.gain],
        autoReapply: autoReapply,
        customPresets: customPresets,
        activeCustomId: activeCustomId,
        keepEqAlive: keepEqAlive,
        windNoise: windNoise,
      );

  Future<void> _persist() async {
    await _store.save(_snapshot());
    await _pushShared();
  }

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
    _eqTimer?.cancel();
    _batteryTimer?.cancel();
    _sub?.cancel();
    _batSub?.cancel();
    _transport.dispose();
    super.dispose();
  }
}
