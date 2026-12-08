# HigSet-40

[English](README.md) · **Español**

App para **iPhone** y **Android** (y Windows) que controla la cancelación de ruido y el ecualizador de los audífonos **Haylou S40**, sin depender de la app oficial. Hecha con Flutter. (En el código el proyecto se llama internamente `hayseat`.)

> **Proyecto no oficial.** HigSet-40 no está afiliado, respaldado ni patrocinado por Haylou. Haylou es una marca de su propietario; «Haylou S40» se menciona solo para indicar con qué audífonos es compatible. Úsala bajo tu propia responsabilidad.

## Qué hace
- **Cancelación de ruido**: Apagado, ANC, Ambiente (transparencia) y Adaptativo, con intensidad del ANC (baja, media, alta) y el interruptor **Antiviento**.
- **Ecualizador**: los presets del S40 y un EQ personalizado de 10 bandas (31 Hz–16 kHz, ±12 dB, como la app oficial) que se edita arrastrando la curva. El EQ se reenvía solo al cambiar el modo ANC. Los EQ personalizados se pueden guardar con nombre.
- **El EQ no se pierde**: los ajustes se guardan en el teléfono y se reenvían al reconectar, al volver a sonar la música y cada 2 minutos. Opcionalmente, la app puede seguir activa en segundo plano.
- **Batería**: el nivel de batería de los audífonos en la portada y en el widget (si los audífonos lo informan).
- **iOS 18+**: widget, controles del Centro de control y de la pantalla bloqueada, y atajos de Siri.
- Diseño azul con animaciones y **modo oscuro automático**, también en el icono y la pantalla de arranque.

## Instalar en iPhone (sin Mac)
1. Descarga `HigSet-40-unsigned.ipa` de la [última versión publicada](../../releases/latest).
2. Instálalo con [SideStore](https://sidestore.io), que lo firma con tu Apple ID. Con un Apple ID gratuito, el widget ocupa un App ID adicional.
3. Empareja el S40 en **Ajustes → Bluetooth** y abre HigSet-40. La app lo encuentra y recuerda los audífonos para las siguientes veces.

## Instalar en Android
1. Descarga `HigSet-40.apk` de la [última versión publicada](../../releases/latest) y ábrelo en el teléfono (permite instalar apps desde el navegador o el gestor de archivos si te lo pide).
2. Empareja el S40 en **Ajustes → Bluetooth**, abre HigSet-40 y pulsa buscar: aparecen tus audífonos emparejados.
3. El único permiso que pide es **Dispositivos cercanos**. Nunca pide la ubicación.

Aún sin probar en un Android real.

## Compilar
El workflow `.github/workflows/build.yml` pasa los tests y genera:
- `HigSet-40-ios-unsigned`: `.ipa` sin firmar (macOS runner).
- `HigSet-40-android`: `HigSet-40.apk` (la compilación falla si el APK acabara con algún permiso de ubicación).
- `HigSet-40-windows`: carpeta con el `.exe`.

Al publicar una versión en GitHub (etiqueta `v*`) se le adjuntan el APK y el IPA automáticamente.

La carpeta `android/` sí está en el repositorio. Las carpetas `ios/` y `windows/` no: el workflow las crea con `flutter create` y añade lo que hay en `ios_extra/` (widget, atajos, icono y pantalla de arranque) con `ci/add_widget.rb`.

En local: `flutter pub get && flutter test`.

## Cómo funciona
El S40 expone un servicio BLE `CF00`; la app escribe tramas `AA BB CC C0 … DD EE FF` en la característica `CF05`. El servicio `AE00` es de actualización de firmware y **la app nunca escribe ahí**. En **Android** las mismas tramas van por Bluetooth clásico SPP/RFCOMM (UUID `0000FD3D-…`), el canal que usa la app oficial en Android, porque el S40 deja de anunciarse por BLE mientras está conectado para el audio. El formato está documentado en `lib/device/s40_codec.dart` y se obtuvo por ingeniería inversa con fines de interoperabilidad. No incluye código ni recursos de la app oficial: la ilustración de los audífonos y el icono son propios.

| Función | Trama (datos) |
|---|---|
| Modo ANC | `08` · `02 04 <modo>` (0 apagado, 1 ANC, 2 ambiente, 4 adaptativo) |
| Antiviento | `08` · `02 0C <0/1>` |
| Intensidad ANC | `F2` · `04 00 0B 01 <0 alta, 1 media, 2 baja>` |
| Batería (lectura) | `02` · `00 00 00 04` → respuesta `02 02 <0-100>` |
| Preset EQ | `F2` · `03 00 07 <preset>` |
| EQ personalizado | `12` · texto con las bandas, y luego preset `F0` |

Sin verificar aún en el dispositivo: el antiviento, la batería y el EQ personalizado.

## Estructura
- `lib/device/`: transportes BLE (iOS) y SPP (Android) y codificador de tramas.
- `lib/state/`: estado, guardado de ajustes y puente con el widget.
- `lib/ui/`: pantallas, tema y componentes animados.
- `ios_extra/`: widget, Centro de control, atajos, icono y pantalla de arranque (Swift).
- `packages/hayseat_shared/`: plugin nativo: comparte estado con el widget de iOS vía App Group y lleva el canal Bluetooth SPP de Android.
- `android/`: proyecto Android (icono, pantalla de arranque y permisos).

## Licencia
[MIT](LICENSE).
