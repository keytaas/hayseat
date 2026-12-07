import 'dart:io';

import 'package:hayseat_shared/hayseat_shared.dart';

/// Sincroniza el estado con el widget y los controles de iOS.
abstract class SharedBridge {
  Future<void> push(Map<String, Object?> values);
  Future<Map<String, Object?>> pull();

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
}
