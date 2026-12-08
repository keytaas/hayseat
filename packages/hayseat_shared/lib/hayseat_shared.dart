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

/// Bluetooth clásico SPP (solo Android), el mismo canal que la app oficial.
class HaySeatSpp {
  static const _channel = MethodChannel('hayseat/spp');
  static const _events = EventChannel('hayseat/spp/events');

  /// Pide "Dispositivos cercanos" (Android 12+). Nunca pide ubicación.
  static Future<bool> ensurePermission() async =>
      await _channel.invokeMethod<bool>('ensurePermission') ?? false;

  /// Audífonos emparejados en Ajustes: {id, name, haylou}.
  static Future<List<Map<String, Object?>>> bonded() async {
    final r = await _channel.invokeListMethod<Map<Object?, Object?>>('bonded') ?? const [];
    return [for (final m in r) m.cast<String, Object?>()];
  }

  static Future<void> connect(String id) => _channel.invokeMethod<void>('connect', {'id': id});

  static Future<void> write(Uint8List bytes) => _channel.invokeMethod<void>('write', bytes);

  static Future<void> disconnect() => _channel.invokeMethod<void>('disconnect');

  /// Eventos: {event: connected|disconnected|acl, id}.
  static Stream<Map<String, Object?>> get events => _events
      .receiveBroadcastStream()
      .map((e) => (e as Map<Object?, Object?>).cast<String, Object?>());
}
