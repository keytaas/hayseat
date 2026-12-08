# HigSet-40

**English** · [Español](README.es.md)

An **iPhone** and **Android** (and Windows) app that controls noise cancelling and the equalizer of **Haylou S40** headphones, without the official app. Built with Flutter. (Internally the code is still called `hayseat`.) The app's interface is currently in Spanish.

> **Unofficial project.** HigSet-40 is not affiliated with, endorsed or sponsored by Haylou. Haylou is a trademark of its owner; "Haylou S40" is mentioned only to say which headphones it works with. Use it at your own risk.

## Features
- **Noise control**: Off, ANC, Ambient (transparency) and Adaptive, with ANC strength (low, medium, high) and a **Wind noise** toggle.
- **Equalizer**: the S40's built-in presets plus a 10-band custom EQ (31 Hz–16 kHz, ±12 dB, like the official app) you edit by dragging the curve. The EQ is re-sent automatically after changing the ANC mode. Custom EQs can be saved with a name.
- **Your EQ sticks**: settings are stored on the phone and re-sent on reconnect, when music starts playing again and every 2 minutes. Optionally the app can stay alive in the background.
- **Battery**: the headphones' battery level on the main screen and in the widget (if the headphones report it).
- **iOS 18+**: home-screen widget, Control Center and Lock Screen controls, and Siri shortcuts.
- Blue design with animations and **automatic dark mode**, including the app icon and launch screen.

## Install on iPhone (no Mac needed)
1. Download `HigSet-40-unsigned.ipa` from the [latest release](../../releases/latest).
2. Install it with [SideStore](https://sidestore.io), which signs it with your Apple ID. With a free Apple ID, the widget uses one extra App ID.
3. Pair the S40 in **Settings → Bluetooth**, then open HigSet-40. The app finds the headphones and remembers them.

## Install on Android
1. Download `HigSet-40.apk` from the [latest release](../../releases/latest) and open it on the phone (allow installing apps from your browser or file manager when asked).
2. Pair the S40 in **Settings → Bluetooth**, then open HigSet-40 and tap search: it lists your paired headphones.
3. The only permission it asks for is **Nearby devices**. It never asks for location.

Not yet tested on a real Android phone.

## Building
The `.github/workflows/build.yml` workflow runs the tests and produces:
- `HigSet-40-ios-unsigned`: unsigned `.ipa` (macOS runner).
- `HigSet-40-android`: `HigSet-40.apk` (the build fails if any location permission ends up in it).
- `HigSet-40-windows`: folder with the `.exe`.

Publishing a release on GitHub (tag `v*`) attaches the APK and the IPA to it automatically.

The `android/` folder is in the repo. The `ios/` and `windows/` folders are not: the workflow creates them with `flutter create` and adds what is in `ios_extra/` (widget, shortcuts, icon and launch screen) with `ci/add_widget.rb`.

Locally: `flutter pub get && flutter test`.

## How it works
The S40 exposes a BLE service `CF00`; the app writes `AA BB CC C0 … DD EE FF` frames to the `CF05` characteristic. Service `AE00` is for firmware updates and **the app never writes to it**. On **Android** the same frames go over classic Bluetooth SPP/RFCOMM (UUID `0000FD3D-…`), the channel the official Android app uses, because the S40 stops advertising over BLE while it is connected for audio. The format is documented in `lib/device/s40_codec.dart` and was obtained by reverse engineering for interoperability. No code or assets from the official app are included: the headphone illustration and the icon are original.

| Function | Frame (data) |
|---|---|
| ANC mode | `08` · `02 04 <mode>` (0 off, 1 ANC, 2 ambient, 4 adaptive) |
| Wind noise | `08` · `02 0C <0/1>` |
| ANC strength | `F2` · `04 00 0B 01 <0 high, 1 medium, 2 low>` |
| Battery (read) | `02` · `00 00 00 04` → reply `02 02 <0-100>` |
| EQ preset | `F2` · `03 00 07 <preset>` |
| Custom EQ | `12` · text with the bands, then preset `F0` |

Not yet verified on the device: wind noise, battery and custom EQ.

## Project layout
- `lib/device/`: BLE (iOS) and SPP (Android) transports and the frame codec.
- `lib/state/`: app state, saved settings and the widget bridge.
- `lib/ui/`: screens, theme and animated components.
- `ios_extra/`: widget, Control Center, shortcuts, icon and launch screen (Swift).
- `packages/hayseat_shared/`: native plugin: shares state with the iOS widget through an App Group, and the Android SPP Bluetooth channel.
- `android/`: Android project (icon, launch screen, permissions).

## License
[MIT](LICENSE).
