import 'package:flutter_test/flutter_test.dart';
import 'package:hayseat/device/fake_transport.dart';
import 'package:hayseat/domain/models.dart';
import 'package:hayseat/state/headphone_controller.dart';
import 'package:hayseat/state/settings_store.dart';
import 'package:hayseat/state/shared_bridge.dart';

Future<HeadphoneController> connected(FakeTransport t,
    {SettingsStore? store, SharedBridge? shared}) async {
  final c = HeadphoneController(t, store: store, shared: shared)..autoReapply = false;
  await c.connect(const DeviceInfo(id: 'x', name: 'x'));
  await Future<void>.delayed(Duration.zero);
  return c;
}

void main() {
  test('guardar preset lo añade, lo activa y lo envía', () async {
    final t = FakeTransport(latency: Duration.zero);
    final shared = NoopSharedBridge();
    final c = await connected(t, shared: shared);
    c.setBandGain(0, 5);
    await c.saveCustomPreset('Gym');
    expect(c.customPresets.single.name, 'Gym');
    expect(c.customPresets.single.gains.first, 5);
    expect(c.eqPreset, EqPreset.custom);
    expect(c.activeCustomId, c.customPresets.single.id);
    expect(t.sentFrames.last, endsWith('00 07 F0 DD EE FF'));
    expect(shared.last['eqPresetId'], 'c:${c.customPresets.single.id}');
    expect(shared.last['customPresets'], contains('"Gym"'));
  });

  test('seleccionar preset guardado restaura sus bandas', () async {
    final t = FakeTransport(latency: Duration.zero);
    final c = await connected(t);
    c.setBandGain(1, -3);
    await c.saveCustomPreset('A');
    final id = c.customPresets.single.id;
    c.resetBands();
    await c.setEqPreset(EqPreset.rock);
    await c.selectCustomPreset(id);
    expect(c.bands[1].gain, -3);
    expect(c.activePresetId, 'c:$id');
  });

  test('borrar preset activo lo desactiva', () async {
    final c = await connected(FakeTransport(latency: Duration.zero));
    await c.saveCustomPreset('B');
    await c.deleteCustomPreset(c.customPresets.single.id);
    expect(c.customPresets, isEmpty);
    expect(c.activeCustomId, isNull);
  });

  test('los presets se guardan entre sesiones', () async {
    final store = MemorySettingsStore();
    final c1 = await connected(FakeTransport(latency: Duration.zero), store: store);
    await c1.saveCustomPreset('Noche');
    final c2 = HeadphoneController(FakeTransport(), store: store);
    await c2.init();
    expect(c2.customPresets.single.name, 'Noche');
  });

  test('pullShared adopta lo que cambió el widget', () async {
    final shared = NoopSharedBridge()
      ..incoming = {'ancMode': 2, 'eqPresetId': 'f:5'};
    final c = HeadphoneController(FakeTransport(), shared: shared);
    await c.init();
    expect(c.ancMode, AncMode.transparency);
    expect(c.eqPreset, EqPreset.bass);
  });

  test('nombre vacío recibe uno por defecto', () async {
    final c = await connected(FakeTransport(latency: Duration.zero));
    await c.saveCustomPreset('  ');
    expect(c.customPresets.single.name, 'Mi EQ 1');
  });
}
