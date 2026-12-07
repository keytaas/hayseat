import 'package:flutter/services.dart';

/// Comparte el estado con el widget de iOS y gestiona "mantener EQ".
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

  /// Activa el audio silencioso que mantiene viva la app en segundo plano.
  static Future<void> setKeepAlive(bool on) => _channel.invokeMethod<void>('setKeepAlive', on);

  /// Se llama cuando otra app empieza a reproducir audio.
  static void onAudioStarted(void Function() handler) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'audioStarted') handler();
    });
  }
}
