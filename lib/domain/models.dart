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
  final double gain; // dB, -6..+6
  final double q;

  EqBand copyWith({double? gain}) =>
      EqBand(frequency: frequency, gain: gain ?? this.gain, q: q);
}

const List<int> kDefaultBandFrequencies = [60, 250, 1000, 4000, 12000];

List<EqBand> defaultBands() =>
    [for (final f in kDefaultBandFrequencies) EqBand(frequency: f)];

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
