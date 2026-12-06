import 'package:flutter/material.dart';

import 'device/fake_transport.dart';
import 'state/headphone_controller.dart';
import 'state/settings_store.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = HeadphoneController(FakeTransport(), store: PrefsSettingsStore());
  await controller.init();
  runApp(HaySeatApp(controller: controller));
}

class HaySeatApp extends StatelessWidget {
  const HaySeatApp({super.key, required this.controller});
  final HeadphoneController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HaySeat',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.pink, useMaterial3: true),
      darkTheme: ThemeData(
          colorSchemeSeed: Colors.pink, brightness: Brightness.dark, useMaterial3: true),
      home: HomePage(controller: controller),
    );
  }
}
