// Compartido por la app (Runner) y la extensión del widget.
import AppIntents
import WidgetKit

enum AncModeAppEnum: Int, AppEnum {
  case off = 0, anc = 1, transparency = 2, adaptive = 4

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Modo ANC"
  static var caseDisplayRepresentations: [AncModeAppEnum: DisplayRepresentation] = [
    .off: "Apagado", .anc: "ANC", .transparency: "Transparencia",
    .adaptive: "Adaptativo",
  ]

  var value: AncModeValue { AncModeValue(rawValue: rawValue) ?? .off }
}

struct EqPresetEntity: AppEntity {
  let id: String
  let name: String

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Preset de EQ"
  static var defaultQuery = EqPresetQuery()
  var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

  init(id: String, name: String) {
    self.id = id
    self.name = name
  }

  init(_ p: EqPresetInfo) { self.init(id: p.id, name: p.name) }
}

struct EqPresetQuery: EntityQuery {
  func entities(for identifiers: [String]) async throws -> [EqPresetEntity] {
    let all = SharedState.allPresets
    return identifiers.compactMap { id in all.first { $0.id == id }.map(EqPresetEntity.init) }
  }

  func suggestedEntities() async throws -> [EqPresetEntity] {
    SharedState.allPresets.map(EqPresetEntity.init)
  }
}

enum HaySeatActions {
  static func setAnc(_ m: AncModeValue) async throws {
    // El S40 quita el EQ al cambiar de modo ANC: se reenvía el EQ actual.
    try await S40Link().send([S40Frames.ancMode(m)] + eqFrames(id: SharedState.eqPresetId))
    SharedState.ancMode = m
    reload()
  }

  static func eqFrames(id: String) -> [Data] {
    guard let p = SharedState.allPresets.first(where: { $0.id == id }) else { return [] }
    if let gains = p.gains {
      return [S40Frames.customEq(gains: gains, sn: 0), S40Frames.eqPreset(0xF0, sn: 1)]
    }
    return [S40Frames.eqPreset(p.code, sn: 1)]
  }

  static func setPreset(id: String) async throws {
    let frames = eqFrames(id: id)
    if frames.isEmpty { throw S40Error.unknownPreset }
    try await S40Link().send(frames)
    SharedState.eqPresetId = id
    reload()
  }

  static func reload() {
    WidgetCenter.shared.reloadAllTimelines()
    ControlCenter.shared.reloadAllControls()
  }
}

struct SetAncModeIntent: AppIntent {
  static var title: LocalizedStringResource = "Cambiar modo ANC"
  static var description = IntentDescription("Cambia la cancelación de ruido de los Haylou S40.")

  @Parameter(title: "Modo") var mode: AncModeAppEnum

  init() {}
  init(mode: AncModeAppEnum) { self.mode = mode }

  func perform() async throws -> some IntentResult {
    try await HaySeatActions.setAnc(mode.value)
    return .result()
  }
}

struct CycleAncIntent: AppIntent {
  static var title: LocalizedStringResource = "Alternar modo ANC"
  static var description = IntentDescription("Pasa de Apagado a ANC a Transparencia.")

  func perform() async throws -> some IntentResult {
    let next: AncModeValue
    switch SharedState.ancMode {
    case .anc: next = .transparency
    case .transparency: next = .off
    default: next = .anc
    }
    try await HaySeatActions.setAnc(next)
    return .result()
  }
}

struct SetEqPresetIntent: AppIntent {
  static var title: LocalizedStringResource = "Poner preset de EQ"
  static var description = IntentDescription("Aplica un preset de ecualizador a los Haylou S40.")

  @Parameter(title: "Preset") var preset: EqPresetEntity

  init() {}
  init(presetId: String, name: String) { self.preset = EqPresetEntity(id: presetId, name: name) }

  func perform() async throws -> some IntentResult {
    try await HaySeatActions.setPreset(id: preset.id)
    return .result()
  }
}

/// Interruptor del Centro de control: encendido = ANC, apagado = Transparencia.
struct AncToggleIntent: SetValueIntent {
  static var title: LocalizedStringResource = "ANC encendido/apagado"

  @Parameter(title: "ANC") var value: Bool

  init() {}

  func perform() async throws -> some IntentResult {
    try await HaySeatActions.setAnc(value ? .anc : .transparency)
    return .result()
  }
}
