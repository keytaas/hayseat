import 'dart:io';

import 'package:hayseat_shared/hayseat_shared.dart';

/// Sincroniza el estado con el widget y los controles de iOS.
abstract class SharedBridge {
  Future<void> push(Map<String, Object?> values);
  Future<Map<String, Object?>> pull();
  Future<void> setKeepAlive(bool on);
  void onAudioStarted(void Function() handler);

  /// Puente real solo en iOS; en el resto (y en tests) no hace nada.
  static SharedBridge platform() => Platform.isIOS ? IosSharedBridge() : NoopSharedBridge();
}

class NoopSharedBridge implements SharedBridge {
  Map<String, Object?> last = const {};
  Map<String, Object?> incoming = const {};
  @override
  Future<void> push(Map<String, Object?> values) async => last = values;
  @override
  Future<Map<String, Object?>> pull() async => incoming;

  bool keepAlive = false;
  void Function()? audioStarted;
  @override
  Future<void> setKeepAlive(bool on) async => keepAlive = on;
  @override
  void onAudioStarted(void Function() handler) => audioStarted = handler;
}

class IosSharedBridge implements SharedBridge {
  @override
  Future<void> push(Map<String, Object?> values) async {
    try {
      await HaySeatShared.push(values);
    } catch (_) {}
  }

  @override
  Future<Map<String, Object?>> pull() async {
    try {
      return await HaySeatShared.pull();
    } catch (_) {
      return const {};
    }
  }

  @override
  Future<void> setKeepAlive(bool on) async {
    try {
      await HaySeatShared.setKeepAlive(on);
    } catch (_) {}
  }

  @override
  void onAudioStarted(void Function() handler) => HaySeatShared.onAudioStarted(handler);
}
