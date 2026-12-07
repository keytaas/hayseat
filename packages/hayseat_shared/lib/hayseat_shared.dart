import 'package:flutter/services.dart';

/// Comparte el estado con el widget y los controles de iOS (App Group).
class HaySeatShared {
  static const _channel = MethodChannel('hayseat/shared');

  /// Escribe valores en el almacén compartido y recarga los widgets.
  /// Un valor null borra la clave.
  static Future<void> push(Map<String, Object?> values) =>
      _channel.invokeMethod<void>('push', values);

  /// Lee el estado que el widget pudo haber cambiado.
  static Future<Map<String, Object?>> pull() async {
    final r = await _channel.invokeMapMethod<String, Object?>('pull');
    return r ?? const {};
  }
}
