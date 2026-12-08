import AppIntents
import SwiftUI
import WidgetKit

struct WidgetConfigIntent: WidgetConfigurationIntent {
  static var title: LocalizedStringResource = "Presets del widget"
  static var description = IntentDescription("Elige los presets de EQ que muestra el widget.")

  @Parameter(title: "Preset 1") var p1: EqPresetEntity?
  @Parameter(title: "Preset 2") var p2: EqPresetEntity?
  @Parameter(title: "Preset 3") var p3: EqPresetEntity?

  init() {}
}

struct HaySeatEntry: TimelineEntry {
  let date: Date
  let anc: AncModeValue
  let presetId: String
  let presets: [EqPresetInfo]
  var battery: Int? = nil
}

struct HaySeatProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> HaySeatEntry {
    HaySeatEntry(date: .now, anc: .anc, presetId: "f:0", presets: Array(EqPresetInfo.factory.prefix(3)), battery: 80)
  }

  func snapshot(for configuration: WidgetConfigIntent, in context: Context) async -> HaySeatEntry {
    entry(configuration)
  }

  func timeline(for configuration: WidgetConfigIntent, in context: Context) async -> Timeline<HaySeatEntry> {
    Timeline(entries: [entry(configuration)], policy: .never)
  }

  private func entry(_ c: WidgetConfigIntent) -> HaySeatEntry {
    let all = SharedState.allPresets
    var chosen = [c.p1, c.p2, c.p3].compactMap { e in all.first { $0.id == e?.id } }
    if chosen.isEmpty {
      // Por defecto: sus presets propios primero, luego Bajos, Rock y Pop.
      let defaults = ["f:5", "f:2", "f:4"].compactMap { id in all.first { $0.id == id } }
      chosen = Array((all.filter { $0.gains != nil } + defaults).prefix(3))
    }
    return HaySeatEntry(date: .now, anc: SharedState.ancMode, presetId: SharedState.eqPresetId, presets: chosen,
                        battery: SharedState.battery)
  }
}

struct HaySeatWidgetView: View {
  @Environment(\.widgetFamily) var family
  let entry: HaySeatEntry

  var body: some View {
    Group {
      if family == .systemSmall { small } else { medium }
    }
    .containerBackground(.fill.tertiary, for: .widget)
  }

  private var small: some View {
    VStack(alignment: .leading, spacing: 6) {
      header
      Text(entry.anc.label).font(.title3.bold()).minimumScaleFactor(0.6).lineLimit(1)
      Spacer(minLength: 0)
      Button(intent: CycleAncIntent()) {
        Label("Cambiar", systemImage: "arrow.triangle.2.circlepath").frame(maxWidth: .infinity)
      }
      .buttonStyle(.borderedProminent)
      .tint(.blue)
    }
  }

  /// Nombre y batería (si se conoce).
  private var header: some View {
    HStack(spacing: 4) {
      Label("HigSet-40", systemImage: "headphones").lineLimit(1)
      Spacer(minLength: 2)
      if let b = entry.battery {
        Image(systemName: batterySymbol(b))
        Text("\(b)%").monospacedDigit()
      }
    }
    .font(.caption)
    .foregroundStyle((entry.battery ?? 100) <= 15 ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
  }

  private func batterySymbol(_ b: Int) -> String {
    switch b {
    case 88...: return "battery.100percent"
    case 63..<88: return "battery.75percent"
    case 38..<63: return "battery.50percent"
    case 13..<38: return "battery.25percent"
    default: return "battery.0percent"
    }
  }

  private var medium: some View {
    VStack(spacing: 8) {
      header
      HStack(spacing: 6) {
        ForEach([AncModeValue.off, .anc, .transparency], id: \.self) { m in
          Button(intent: SetAncModeIntent(mode: AncModeAppEnum(rawValue: m.rawValue) ?? .off)) {
            VStack(spacing: 2) {
              Image(systemName: m.symbol)
              Text(m.label).font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
          }
          .buttonStyle(.bordered)
          .tint(entry.anc == m ? .blue : .gray)
        }
      }
      HStack(spacing: 6) {
        ForEach(entry.presets, id: \.id) { p in
          Button(intent: SetEqPresetIntent(presetId: p.id, name: p.name)) {
            Text(p.name).font(.caption).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
          }
          .buttonStyle(.bordered)
          .tint(entry.presetId == p.id ? .blue : .gray)
        }
      }
    }
  }
}

struct HaySeatWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: "HaySeatWidget", intent: WidgetConfigIntent.self, provider: HaySeatProvider()) {
      HaySeatWidgetView(entry: $0)
    }
    .configurationDisplayName("HigSet-40")
    .description("Cambia el ANC y el ecualizador de tus Haylou S40.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}
