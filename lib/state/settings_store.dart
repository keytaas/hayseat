import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/models.dart';

/// Ajustes guardados en el teléfono, para reaplicarlos al reconectar.
/// Así el EQ no se pierde aunque la app no esté abierta (requisito clave:
/// la app oficial lo pierde).
class SavedSettings {
  const SavedSettings({
    this.lastDeviceId,
    this.ancMode = AncMode.off,
    this.ancLevel = AncLevel.high,
    this.eqPreset = EqPreset.defaultEq,
    this.bandGains,
    this.autoReapply = true,
    this.customPresets = const [],
    this.activeCustomId,
    this.keepEqAlive = true,
    this.windNoise = false,
  });

  final String? lastDeviceId;
  final AncMode ancMode;
  final AncLevel ancLevel;
  final EqPreset eqPreset;
  final List<double>? bandGains;
  final bool autoReapply;
  final List<CustomPreset> customPresets;
  final String? activeCustomId;
  final bool keepEqAlive;
  final bool windNoise;
}

abstract class SettingsStore {
  Future<SavedSettings> load();
  Future<void> save(SavedSettings s);
}

class MemorySettingsStore implements SettingsStore {
  SavedSettings value = const SavedSettings();
  @override
  Future<SavedSettings> load() async => value;
  @override
  Future<void> save(SavedSettings s) async => value = s;
}

class PrefsSettingsStore implements SettingsStore {
  static const _k = 'hayseat.';

  @override
  Future<SavedSettings> load() async {
    final p = await SharedPreferences.getInstance();
    T byName<T extends Enum>(List<T> values, String key, T def) {
      final n = p.getString('$_k$key');
      return values.firstWhere((v) => v.name == n, orElse: () => def);
    }

    return SavedSettings(
      lastDeviceId: p.getString('${_k}lastDeviceId'),
      ancMode: byName(AncMode.values, 'ancMode', AncMode.off),
      ancLevel: byName(AncLevel.values, 'ancLevel', AncLevel.high),
      eqPreset: byName(EqPreset.values, 'eqPreset', EqPreset.defaultEq),
      bandGains: p.getStringList('${_k}bandGains')?.map(double.parse).toList(),
      autoReapply: p.getBool('${_k}autoReapply') ?? true,
      customPresets: _decodePresets(p.getString('${_k}customPresets')),
      activeCustomId: p.getString('${_k}activeCustomId'),
      keepEqAlive: p.getBool('${_k}keepEqAlive') ?? true,
      windNoise: p.getBool('${_k}windNoise') ?? false,
    );
  }

  @override
  Future<void> save(SavedSettings s) async {
    final p = await SharedPreferences.getInstance();
    if (s.lastDeviceId != null) await p.setString('${_k}lastDeviceId', s.lastDeviceId!);
    await p.setString('${_k}ancMode', s.ancMode.name);
    await p.setString('${_k}ancLevel', s.ancLevel.name);
    await p.setString('${_k}eqPreset', s.eqPreset.name);
    if (s.bandGains != null) {
      await p.setStringList('${_k}bandGains', s.bandGains!.map((g) => '$g').toList());
    }
    await p.setBool('${_k}autoReapply', s.autoReapply);
    await p.setString('${_k}customPresets', encodePresets(s.customPresets));
    await p.remove('${_k}simulated'); // ajuste del antiguo modo de prueba
    await p.setBool('${_k}keepEqAlive', s.keepEqAlive);
    await p.setBool('${_k}windNoise', s.windNoise);
    if (s.activeCustomId == null) {
      await p.remove('${_k}activeCustomId');
    } else {
      await p.setString('${_k}activeCustomId', s.activeCustomId!);
    }
  }

  static List<CustomPreset> _decodePresets(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      return [
        for (final e in jsonDecode(raw) as List) CustomPreset.fromJson(e as Map<String, dynamic>),
      ];
    } catch (_) {
      return const [];
    }
  }
}

String encodePresets(List<CustomPreset> presets) =>
    jsonEncode([for (final p in presets) p.toJson()]);
