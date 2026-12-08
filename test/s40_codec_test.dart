import 'package:flutter_test/flutter_test.dart';
import 'package:hayseat/device/s40_codec.dart';
import 'package:hayseat/domain/models.dart';

String hex(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0')).join(' ').toUpperCase();

void main() {
  // Ejemplos del documento de protocolo (sn = 00).
  test('ANC on', () {
    expect(hex(S40Codec.setAncMode(AncMode.anc)), 'AA BB CC C0 08 00 04 00 02 04 01 DD EE FF');
  });

  test('Transparencia', () {
    expect(hex(S40Codec.setAncMode(AncMode.transparency)),
        'AA BB CC C0 08 00 04 00 02 04 02 DD EE FF');
  });

  test('ANC nivel alto', () {
    expect(hex(S40Codec.setAncLevel(AncLevel.high)),
        'AA BB CC C0 F2 00 06 00 04 00 0B 01 00 DD EE FF');
  });

  test('EQ rock', () {
    expect(
        hex(S40Codec.setEqPreset(EqPreset.rock)), 'AA BB CC C0 F2 00 05 00 03 00 07 02 DD EE FF');
  });

  test('sn cíclico', () {
    final c = S40Codec();
    for (var i = 0; i < 256; i++) {
      c.nextSn();
    }
    expect(c.nextSn(), 0);
  });

  test('texto EQ personalizado', () {
    final t = S40Codec.customEqText(const [
      EqBand(frequency: 60, gain: 3),
      EqBand(frequency: 1000, gain: -2.5, q: 0.7),
    ]);
    expect(t, '0.0,0.0,2,1,3.0,60,1.0,1,-2.5,1000,0.7,\n0.0,0.0,2,1,3.0,60,1.0,1,-2.5,1000,0.7,');
  });

  test('parse: tramas partidas, basura y sobrante', () {
    final buf = <int>[0x01, 0x02];
    buf.addAll(S40Codec.setEqPreset(EqPreset.pop, sn: 7));
    final second = S40Codec.setAncMode(AncMode.off, sn: 8);
    buf.addAll(second.sublist(0, 5));
    final frames = S40Codec.parse(buf);
    expect(frames, hasLength(1));
    expect(frames.first.cmd, 0xF2);
    expect(frames.first.sn, 7);
    expect(frames.first.data, [0x03, 0x00, 0x07, 0x04]);
    expect(buf, second.sublist(0, 5));
    buf.addAll(second.sublist(5));
    final more = S40Codec.parse(buf);
    expect(more.single.cmd, 0x08);
    expect(buf, isEmpty);
  });

  test('antiviento es el atributo 0x0C de SET_DEVICE_INFO', () {
    expect(hex(S40Codec.setWindNoise(true)), 'AA BB CC C0 08 00 04 00 02 0C 01 DD EE FF');
    expect(hex(S40Codec.setWindNoise(false)), 'AA BB CC C0 08 00 04 00 02 0C 00 DD EE FF');
  });

  test('pedir y leer la batería', () {
    expect(hex(S40Codec.getBattery()), 'AA BB CC C0 02 00 05 00 00 00 00 04 DD EE FF');
    final f = S40Codec.parse([
      ...S40Codec.frame(0x02, [0x00, 0x02, 0x02, 0x4B])
    ]).single;
    expect(S40Codec.parseBattery(f), 75);
  });
}
