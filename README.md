# HaySeat

Control de modos ANC y ecualizador para audífonos **Haylou S40**, en iOS (prioridad) y Windows. Hecho con Flutter.

## Estado
- Interfaz completa: modos ANC, nivel de ANC, presets de EQ y EQ personalizado de 5 bandas.
- Diseño azul con animaciones (portada con ondas según el modo ANC, selector deslizante, curva de EQ arrastrable) y **modo oscuro automático** que sigue al sistema, también en el icono (iOS 18+) y la pantalla de arranque (`ios_extra/Assets.xcassets`, `ios_extra/LaunchScreen.storyboard`).
- Solo Bluetooth real; el transporte simulado vive en `test/support/` para los tests.
- Codificador de tramas S40 según el APK oficial (`lib/device/s40_codec.dart`), con tests.
- **Bluetooth real (`BleTransport`)**: usa el servicio CF00: escribir las tramas en CF05 cambia ANC y EQ (**verificado en un S40 real**). CF06 no responde. **AE00/AE01 es el canal de actualización de firmware: la app nunca escribe ahí.**
- **El EQ no se pierde**: los ajustes se guardan en el teléfono y se reenvían cada vez que los audífonos se reconectan. En iOS, el modo `bluetooth-central` permite que el sistema despierte la app en segundo plano para hacerlo.

## Suposiciones sin verificar
- Por qué la app oficial pierde el EQ (¿lo resetea el audífono al desconectarse?).
- Formato del texto de EQ personalizado y uso del preset 0xF0 después.
- El primer byte de datos de la respuesta es el código de estado.

## Compilar sin Mac
Al subir el código a GitHub, el workflow `.github/workflows/build.yml` pasa los tests y genera:
- `HaySeat-ios-unsigned` (.ipa): instálela con SideStore, que la firma con su Apple ID.
- `HaySeat-windows`: carpeta con el .exe.

Las carpetas `ios/` y `windows/` las genera el workflow con `flutter create` si no existen.

## Widget, Centro de control y Siri (iOS 18+)
- **Widget** (pequeño y mediano): botones de ANC / Transparencia / Apagado y 3 presets de EQ (configurables al mantener pulsado el widget).
- **Centro de control y pantalla bloqueada**: interruptor ANC ↔ Transparencia, botón de ciclo de modo y botón de preset de EQ configurable.
- **Siri / Atajos**: acciones «Alternar ANC», «Modo ANC» y «Preset EQ».
- El código Swift está en `ios_extra/`; `ci/add_widget.rb` lo añade al proyecto que genera `flutter create` en la compilación.
- La app y el widget comparten estado por un App Group (`group.com.hayseat.hayseat`, que SideStore reescribe vía `ALTAppGroups`).
- Con Apple ID gratis el widget consume un App ID extra en SideStore.

## Presets personalizados
En el ecualizador personalizado, «Guardar preset» lo guarda con nombre. Aparece con una estrella junto a los de fábrica (mantener pulsado o la ✕ para borrarlo) y en el widget y el Centro de control.
