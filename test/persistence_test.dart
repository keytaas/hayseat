import 'package:flutter_test/flutter_test.dart';
import 'support/fake_transport.dart';
import 'package:hayseat/domain/models.dart';
import 'package:hayseat/state/headphone_controller.dart';
import 'package:hayseat/state/settings_store.dart';
import 'package:hayseat/state/shared_bridge.dart';

void main() {
  test('al abrir, reconecta y reenvía el EQ guardado sin buscar', () async {
    final store = MemorySettingsStore()
      ..value = const SavedSettings(lastDeviceId: 'abc', eqPreset: EqPreset.bass);
    final t = FakeTransport(latency: Duration.zero);
    final c = HeadphoneController(t, store: store);
    await c.init();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(c.link, LinkState.connected);
    expect(c.eqPreset, EqPreset.bass);
    expect(t.sentFrames.last, 'AA BB CC C0 F2 00 05 01 03 00 07 05 DD EE FF');
  });

  test('si el enlace se cae y vuelve, reaplica el EQ', () async {
    final store = MemorySettingsStore()
      ..value = const SavedSettings(lastDeviceId: 'abc', eqPreset: EqPreset.rock);
    final t = FakeTransport(latency: Duration.zero);
    final c = HeadphoneController(t, store: store);
    await c.init();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    final before = t.sentFrames.length;
    t.dropLink();
    await Future<void>.delayed(Duration.zero);
    expect(c.link, LinkState.disconnected);
    await c.onResume(); // reconecta
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(c.link, LinkState.connected);
    expect(t.sentFrames.length, greaterThan(before));
    expect(t.sentFrames.last, endsWith('00 07 02 DD EE FF'));
  });

  test('cuando vuelve a sonar música se reenvía solo el EQ', () async {
    final shared = NoopSharedBridge();
    final store = MemorySettingsStore()
      ..value = const SavedSettings(lastDeviceId: 'abc', eqPreset: EqPreset.pop);
    final t = FakeTransport(latency: Duration.zero);
    final c = HeadphoneController(t, store: store, shared: shared);
    await c.init();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(shared.keepAlive, isTrue);
    final before = t.sentFrames.length;
    shared.audioStarted!();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(t.sentFrames.length, before + 1);
    expect(t.sentFrames.last, endsWith('00 07 04 DD EE FF'));
  });

  test('desactivar mantener EQ se guarda y apaga el audio silencioso', () async {
    final shared = NoopSharedBridge();
    final store = MemorySettingsStore();
    final c = HeadphoneController(FakeTransport(), store: store, shared: shared);
    await c.init();
    await c.setKeepEqAlive(false);
    expect(shared.keepAlive, isFalse);
    expect(store.value.keepEqAlive, isFalse);
  });

  test('los EQ guardados con 5 bandas pasan a 10 sin perder la forma', () async {
    final store = MemorySettingsStore()
      ..value = const SavedSettings(
        bandGains: [6, 0, 0, 0, -6],
        customPresets: [CustomPreset(id: 'a', name: 'Viejo', gains: [6, 3, 0, 3, 6])],
      );
    final c = HeadphoneController(FakeTransport(latency: Duration.zero), store: store);
    await c.init();
    expect(c.bands, hasLength(10));
    expect(c.bands.first.gain, 6);
    expect(c.bands.last.gain, -6);
    expect(c.customPresets.single.gains, hasLength(10));
    expect(c.customPresets.single.gains[5], 0); // 1 kHz
  });
}
