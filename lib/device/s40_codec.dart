import 'dart:convert';
import 'dart:typed_data';

import '../domain/models.dart';

/// Codificador de tramas del Haylou S40.
///
/// Trama: AA BB CC | C0 | cmd | len_hi len_lo | sn | datos... | DD EE FF
/// donde len = datos.length + 1 (incluye sn). Sin checksum.
/// Formato obtenido por ingeniería inversa del protocolo, con fines de
/// interoperabilidad. ANC, nivel ANC y presets EQ verificados en un S40 real.
class S40Codec {
  static const List<int> header = [0xAA, 0xBB, 0xCC];
  static const int direction = 0xC0;
  static const List<int> footer = [0xDD, 0xEE, 0xFF];

  static const int cmdGetDeviceInfo = 0x02;
  static const int cmdSetDeviceInfo = 0x08;
  static const int cmdSendDeviceFile = 0x12;
  static const int cmdSetDeviceConfig = 0xF2;
  static const int cmdGetDeviceConfig = 0xF3;

  static const int attrAncMode = 0x04;

  /// Antiviento: interruptor 01/00 que actúa sobre el ANC (no es un modo).
  static const int attrWindNoise = 0x0C;
  static const int cfgEqPreset = 0x0007;
  static const int cfgAncLevel = 0x000B;

  int _sn = 0;

  /// Número de secuencia siguiente (0..255, cíclico).
  int nextSn() {
    final s = _sn;
    _sn = (_sn + 1) & 0xFF;
    return s;
  }

  static Uint8List frame(int cmd, List<int> data, {int sn = 0}) {
    final len = data.length + 1;
    return Uint8List.fromList([
      ...header,
      direction,
      cmd & 0xFF,
      (len >> 8) & 0xFF,
      len & 0xFF,
      sn & 0xFF,
      ...data,
      ...footer,
    ]);
  }

  static Uint8List setAncMode(AncMode mode, {int sn = 0}) =>
      frame(cmdSetDeviceInfo, [0x02, attrAncMode, mode.code], sn: sn);

  /// Pide la batería: GET_DEVICE_INFO con la máscara de atributos en 4 bytes
  /// big-endian; la batería es el bit 0x04 (atributo nº 2).
  static Uint8List getBattery({int sn = 0}) =>
      frame(cmdGetDeviceInfo, const [0x00, 0x00, 0x00, 0x04], sn: sn);

  /// Batería (0-100) de una respuesta GET_DEVICE_INFO. Los atributos vienen
  /// como [longitud, id, valor...]; la batería es id 2 con un byte.
  /// [SUPOSICIÓN] puede haber un byte de estado antes: se busca el patrón.
  static int? parseBattery(S40Frame f) {
    if (f.cmd != cmdGetDeviceInfo) return null;
    final d = f.data;
    for (var i = 0; i + 2 < d.length; i++) {
      if (d[i] == 0x02 && d[i + 1] == 0x02 && d[i + 2] <= 100) return d[i + 2];
    }
    return null;
  }

  static Uint8List setWindNoise(bool on, {int sn = 0}) =>
      frame(cmdSetDeviceInfo, [0x02, attrWindNoise, on ? 0x01 : 0x00], sn: sn);

  static Uint8List setAncLevel(AncLevel level, {int sn = 0}) => frame(
      cmdSetDeviceConfig, [0x04, (cfgAncLevel >> 8) & 0xFF, cfgAncLevel & 0xFF, 0x01, level.code],
      sn: sn);

  static Uint8List setEqPreset(EqPreset preset, {int sn = 0}) =>
      frame(cmdSetDeviceConfig, [0x03, (cfgEqPreset >> 8) & 0xFF, cfgEqPreset & 0xFF, preset.code],
          sn: sn);

  static Uint8List getConfig(int cfgId, {int sn = 0}) =>
      frame(cmdGetDeviceConfig, [(cfgId >> 8) & 0xFF, cfgId & 0xFF], sn: sn);

  /// Texto del EQ personalizado: "ganL,ganR,N,tipo,gan,frec,Q,...," repetido
  /// en dos líneas. [SUPOSICIÓN] ganancias globales 0 y todas las bandas tipo
  /// 1 (peak); formato numérico sin verificar en el dispositivo.
  static String customEqText(List<EqBand> bands) {
    final b = StringBuffer('0,0,${bands.length},');
    for (final band in bands) {
      b.write('1,${_num(band.gain)},${band.frequency},${_num(band.q)},');
    }
    final line = b.toString();
    return '$line\n$line';
  }

  static Uint8List setCustomEq(List<EqBand> bands, {int sn = 0}) {
    final ascii = const AsciiCodec().encode(customEqText(bands));
    final payloadLen = ascii.length + 1;
    return frame(cmdSendDeviceFile, [(payloadLen >> 8) & 0xFF, payloadLen & 0xFF, 0x01, ...ascii],
        sn: sn);
  }

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  /// Extrae las tramas completas de un buffer de entrada. Devuelve las tramas
  /// y deja en [buffer] los bytes sobrantes.
  static List<S40Frame> parse(List<int> buffer) {
    final out = <S40Frame>[];
    var i = 0;
    while (true) {
      final start = _indexOfHeader(buffer, i);
      if (start < 0 || buffer.length - start < 11) {
        i = start < 0 ? buffer.length : start;
        break;
      }
      final len = (buffer[start + 5] << 8) | buffer[start + 6];
      final end = start + 7 + len; // índice del footer
      if (buffer.length < end + 3) {
        i = start;
        break;
      }
      if (buffer[end] == 0xDD && buffer[end + 1] == 0xEE && buffer[end + 2] == 0xFF) {
        out.add(S40Frame(
          direction: buffer[start + 3],
          cmd: buffer[start + 4],
          sn: buffer[start + 7],
          data: Uint8List.fromList(buffer.sublist(start + 8, end)),
        ));
        i = end + 3;
      } else {
        i = start + 1; // trama corrupta: busca la siguiente cabecera
      }
    }
    buffer.removeRange(0, i);
    return out;
  }

  static int _indexOfHeader(List<int> b, int from) {
    for (var k = from; k + 2 < b.length; k++) {
      if (b[k] == 0xAA && b[k + 1] == 0xBB && b[k + 2] == 0xCC) return k;
    }
    return -1;
  }
}

class S40Frame {
  S40Frame({required this.direction, required this.cmd, required this.sn, required this.data});
  final int direction;
  final int cmd;
  final int sn;
  final Uint8List data;

  /// Estado de respuesta: 0 OK, 1 fallo, 2 cmd desconocido, 3 ocupado,
  /// 7 parámetro, 9 no soportado. [SUPOSICIÓN] es el primer byte de datos.
  int? get status => data.isEmpty ? null : data.first;
}
