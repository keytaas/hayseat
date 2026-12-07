import 'package:flutter/material.dart';

import 'device/ble_transport.dart';
import 'device/fake_transport.dart';
import 'device/headphone_transport.dart';
import 'state/headphone_controller.dart';
import 'state/settings_store.dart';
import 'state/shared_bridge.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  HeadphoneTransport make(bool simulated) => simulated ? FakeTransport() : BleTransport();
  final controller = HeadphoneController(
    FakeTransport(),
    store: PrefsSettingsStore(),
    shared: SharedBridge.platform(),
    transportFactory: make,
  );
  await controller.init();
  runApp(HaySeatApp(controller: controller));
}

class HaySeatApp extends StatefulWidget {
  const HaySeatApp({super.key, required this.controller});
  final HeadphoneController controller;

  @override
  State<HaySeatApp> createState() => _HaySeatAppState();
}

class _HaySeatAppState extends State<HaySeatApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Lo que cambió el widget mientras la app estaba en segundo plano.
    if (state == AppLifecycleState.resumed) widget.controller.onResume();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HaySeat',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.pink, useMaterial3: true),
      darkTheme: ThemeData(
          colorSchemeSeed: Colors.pink, brightness: Brightness.dark, useMaterial3: true),
      home: HomePage(controller: widget.controller),
    );
  }
}
