import AppIntents

/// Acciones para Siri y la app Atajos.
struct HaySeatShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(intent: CycleAncIntent(),
                phrases: ["Cambia el modo de ruido en \(.applicationName)"],
                shortTitle: "Alternar ANC", systemImageName: "headphones")
    AppShortcut(intent: SetAncModeIntent(),
                phrases: ["Pon el modo ANC en \(.applicationName)"],
                shortTitle: "Modo ANC", systemImageName: "waveform.slash")
    AppShortcut(intent: SetEqPresetIntent(),
                phrases: ["Pon un preset de ecualizador en \(.applicationName)"],
                shortTitle: "Preset EQ", systemImageName: "slider.vertical.3")
  }
}
