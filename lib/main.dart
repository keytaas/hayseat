import 'dart:io';

import 'package:flutter/material.dart';

import 'device/ble_transport.dart';
import 'device/headphone_transport.dart';
import 'device/spp_transport.dart';
import 'state/headphone_controller.dart';
import 'state/settings_store.dart';
import 'state/shared_bridge.dart';
import 'ui/home_page.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // iOS: BLE (CF00/CF05, verificado). Android: SPP clásico, como la app oficial.
  final HeadphoneTransport transport = Platform.isAndroid ? SppTransport() : BleTransport();
  final controller = HeadphoneController(
    transport,
    store: PrefsSettingsStore(),
    shared: SharedBridge.platform(),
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
      title: 'HigSet-40',
      debugShowCheckedModeBanner: false,
      // Claro u oscuro según el sistema.
      themeMode: ThemeMode.system,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: HomePage(controller: widget.controller),
    );
  }
}
