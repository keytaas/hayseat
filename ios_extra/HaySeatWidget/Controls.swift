import AppIntents
import SwiftUI
import WidgetKit

struct AncValueProvider: ControlValueProvider {
  var previewValue: Bool { true }
  func currentValue() async throws -> Bool { SharedState.ancMode == .anc }
}

/// Centro de control / pantalla bloqueada: ANC ↔ Transparencia.
struct AncToggleControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "com.hayseat.anc-toggle", provider: AncValueProvider()) { isOn in
      ControlWidgetToggle("Cancelación de ruido", isOn: isOn, action: AncToggleIntent()) { on in
        Label(on ? "ANC" : "Transparencia", systemImage: on ? "waveform.slash" : "ear")
      }
    }
    .displayName("ANC HigSet-40")
    .description("Alterna entre ANC y Transparencia.")
  }
}

struct AncCycleControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "com.hayseat.anc-cycle") {
      ControlWidgetButton(action: CycleAncIntent()) {
        Label("Modo ANC", systemImage: "headphones")
      }
    }
    .displayName("Modo ANC (ciclo)")
    .description("Apagado → ANC → Transparencia.")
  }
}

struct PresetControlConfig: ControlConfigurationIntent {
  static var title: LocalizedStringResource = "Preset de EQ"
  @Parameter(title: "Preset") var preset: EqPresetEntity?
  init() {}
}

struct PresetControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    AppIntentControlConfiguration(kind: "com.hayseat.eq-preset", intent: PresetControlConfig.self) { config in
      ControlWidgetButton(action: SetEqPresetIntent(presetId: config.preset?.id ?? "f:0",
                                                    name: config.preset?.name ?? "Original")) {
        Label(config.preset?.name ?? "Preset EQ", systemImage: "slider.vertical.3")
      }
    }
    .displayName("Preset EQ HigSet-40")
    .description("Aplica el preset que elijas, incluidos los tuyos.")
    .promptsForUserConfiguration()
  }
}
