import 'dart:math' as math;

/// Modos ANC del S40 (atributo 0x04 de SET_DEVICE_INFO). El antiviento no es
/// un modo: es un interruptor aparte (atributo 0x0C) que actúa sobre el ANC.
enum AncMode {
  off(0, 'Apagado'),
  anc(1, 'ANC'),
  transparency(2, 'Transparencia'),
  adaptive(4, 'Adaptativo');

  const AncMode(this.code, this.label);
  final int code;
  final String label;
}

/// Intensidad del ANC (config 0x000B).
enum AncLevel {
  high(0, 'Alto'),
  medium(1, 'Medio'),
  low(2, 'Bajo');

  const AncLevel(this.code, this.label);
  final int code;
  final String label;
}

/// Presets de ecualización (config 0x0007).
enum EqPreset {
  defaultEq(0x00, 'Original'),
  vocal(0x01, 'Voz'),
  rock(0x02, 'Rock'),
  classical(0x03, 'Clásica'),
  pop(0x04, 'Pop'),
  bass(0x05, 'Bajos'),
  subwoofer(0x06, 'Subwoofer'),
  soft(0x07, 'Suave'),
  outdoor(0x08, 'Exterior'),
  custom(0xF0, 'Personalizado');

  const EqPreset(this.code, this.label);
  final int code;
  final String label;
}

/// Una banda del EQ personalizado (filtro de pico).
class EqBand {
  const EqBand({required this.frequency, this.gain = 0, this.q = 1.0});
  final int frequency; // Hz
  final double gain; // dB, -kEqMaxGain..+kEqMaxGain
  final double q;

  EqBand copyWith({double? gain}) => EqBand(frequency: frequency, gain: gain ?? this.gain, q: q);
}

/// Bandas del EQ personalizado: las mismas 10 que usa la app oficial.
const List<int> kDefaultBandFrequencies = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];

/// Ganancia máxima por banda (dB), como en la app oficial.
const double kEqMaxGain = 12;

/// Bandas de las versiones anteriores (5 bandas, ±6 dB).
const List<int> kLegacyBandFrequencies = [60, 250, 1000, 4000, 12000];

/// Adapta ganancias guardadas con 5 bandas a las 10 actuales, interpolando
/// en escala logarítmica de frecuencia.
List<double> migrateGains(List<double> g) {
  if (g.length == kDefaultBandFrequencies.length) return g;
  if (g.length != kLegacyBandFrequencies.length)
    return [for (final _ in kDefaultBandFrequencies) 0];
  double lg(num f) => math.log(f) / math.ln2;
  final xs = [for (final f in kLegacyBandFrequencies) lg(f)];
  return [
    for (final f in kDefaultBandFrequencies)
      () {
        final x = lg(f);
        if (x <= xs.first) return g.first;
        if (x >= xs.last) return g.last;
        var i = 0;
        while (xs[i + 1] < x) {
          i++;
        }
        final t = (x - xs[i]) / (xs[i + 1] - xs[i]);
        return ((g[i] + (g[i + 1] - g[i]) * t) * 2).roundToDouble() / 2;
      }(),
  ];
}

List<EqBand> defaultBands() => [for (final f in kDefaultBandFrequencies) EqBand(frequency: f)];

class DeviceInfo {
  const DeviceInfo({required this.id, required this.name});
  final String id;
  final String name;
}

enum LinkState { disconnected, connecting, connected }

/// EQ personalizado guardado con nombre por el usuario.
class CustomPreset {
  const CustomPreset({required this.id, required this.name, required this.gains});
  final String id;
  final String name;
  final List<double> gains;

  Map<String, Object> toJson() => {'id': id, 'name': name, 'gains': gains};

  factory CustomPreset.fromJson(Map<String, dynamic> j) => CustomPreset(
        id: j['id'] as String,
        name: j['name'] as String,
        gains: [for (final g in j['gains'] as List) (g as num).toDouble()],
      );
}
