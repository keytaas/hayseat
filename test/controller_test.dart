import 'package:flutter_test/flutter_test.dart';
import 'support/fake_transport.dart';
import 'package:hayseat/domain/models.dart';
import 'package:hayseat/state/headphone_controller.dart';
import 'package:hayseat/state/settings_store.dart';
import 'package:hayseat/state/shared_bridge.dart';

void main() {
  test('conectar y cambiar ANC envía la trama correcta', () async {
    final t = FakeTransport(latency: Duration.zero);
    final c = HeadphoneController(t)..autoReapply = false;
    await c.scan();
    expect(c.devices, hasLength(1));
    await c.connect(c.devices.first);
    await Future<void>.delayed(Duration.zero);
    expect(c.link, LinkState.connected);

    await c.setAncMode(AncMode.anc);
    expect(c.ancMode, AncMode.anc);
    // Primero el modo ANC y después se reenvía el EQ (el S40 lo quita al cambiar de modo).
    expect(t.sentFrames[t.sentFrames.length - 2], 'AA BB CC C0 08 00 04 00 02 04 01 DD EE FF');
    expect(t.sentFrames.last, endsWith('00 07 00 DD EE FF'));
  });

  test('si el comando falla, vuelve al estado anterior', () async {
    final t = FakeTransport(latency: Duration.zero, failRate: 1);
    final c = HeadphoneController(t);
    await c.connect(const DeviceInfo(id: 'x', name: 'x'));
    await c.setEqPreset(EqPreset.rock);
    expect(c.eqPreset, EqPreset.defaultEq);
    expect(c.error, isNotNull);
  });

  test('EQ personalizado envía archivo y luego preset 0xF0', () async {
    final t = FakeTransport(latency: Duration.zero);
    final c = HeadphoneController(t)..autoReapply = false;
    await c.connect(const DeviceInfo(id: 'x', name: 'x'));
    c.setBandGain(0, 4);
    await c.applyCustomEq();
    expect(c.eqPreset, EqPreset.custom);
    expect(t.sentFrames, hasLength(2));
    expect(t.sentFrames.first.startsWith('AA BB CC C0 12'), isTrue);
    expect(t.sentFrames.last, endsWith('00 07 F0 DD EE FF'));
  });

  test('al reconectar reaplica ANC y EQ guardados', () async {
    final store = MemorySettingsStore();
    final t1 = FakeTransport(latency: Duration.zero);
    final c1 = HeadphoneController(t1, store: store);
    await c1.connect(const DeviceInfo(id: 'x', name: 'x'));
    await Future<void>.delayed(Duration.zero);
    await c1.setAncMode(AncMode.transparency);
    await c1.setEqPreset(EqPreset.rock);

    // Nueva sesión de la app: carga lo guardado y reconecta.
    final t2 = FakeTransport(latency: Duration.zero);
    final c2 = HeadphoneController(t2, store: store);
    await c2.init();
    expect(c2.eqPreset, EqPreset.rock);
    expect(c2.lastDeviceId, 'x');
    // init() reconecta solo a los audífonos guardados y reaplica.
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(c2.link, LinkState.connected);
    expect(t2.sentFrames, [
      'AA BB CC C0 08 00 04 00 02 04 02 DD EE FF',
      'AA BB CC C0 F2 00 05 01 03 00 07 02 DD EE FF',
    ]);
  });

  test('antiviento se envía, se guarda y se reaplica con el ANC', () async {
    final store = MemorySettingsStore();
    final t = FakeTransport(latency: Duration.zero);
    final c = HeadphoneController(t, store: store)..autoReapply = false;
    await c.connect(const DeviceInfo(id: 'x', name: 'x'));
    await Future<void>.delayed(Duration.zero);
    await c.setAncMode(AncMode.anc);
    await c.setWindNoise(true);
    expect(t.sentFrames[t.sentFrames.length - 2], endsWith('02 0C 01 DD EE FF'));
    expect(t.sentFrames.last, endsWith('00 07 00 DD EE FF'));
    expect(store.value.windNoise, isTrue);
    t.sentFrames.clear();
    await c.reapplyAll();
    expect(t.sentFrames.any((f) => f.endsWith('02 0C 01 DD EE FF')), isTrue);
  });

  test('al conectar pide la batería y la muestra', () async {
    final shared = NoopSharedBridge();
    final t = FakeTransport(latency: Duration.zero)..batteryLevel = 80;
    final c = HeadphoneController(t, shared: shared)..autoReapply = false;
    await c.connect(const DeviceInfo(id: 'x', name: 'x'));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(c.battery, 80);
    expect(shared.last['battery'], 80);
    t.dropLink();
    await Future<void>.delayed(Duration.zero);
    expect(c.battery, isNull);
  });
}
