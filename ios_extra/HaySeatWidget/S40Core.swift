// Compartido por la app (Runner) y la extensión del widget.
import CoreBluetooth
import Foundation

// MARK: - Modelos

enum AncModeValue: Int, CaseIterable {
  case off = 0, anc = 1, transparency = 2, adaptive = 4

  var label: String {
    switch self {
    case .off: return "Apagado"
    case .anc: return "ANC"
    case .transparency: return "Transparencia"
    case .adaptive: return "Adaptativo"
    }
  }

  var symbol: String {
    switch self {
    case .off: return "speaker.wave.1"
    case .anc: return "waveform.slash"
    case .transparency: return "ear"
    case .adaptive: return "wand.and.stars"
    }
  }
}

struct CustomPresetDTO: Codable, Hashable {
  let id: String
  let name: String
  let gains: [Double]
}

/// Preset de EQ visto por el widget. id: "f:<código>" de fábrica, "c:<id>" propio.
struct EqPresetInfo: Hashable {
  let id: String
  let name: String
  let code: Int
  let gains: [Double]?

  static let factory: [EqPresetInfo] = [
    (0x00, "Original"), (0x01, "Voz"), (0x02, "Rock"), (0x03, "Clásica"), (0x04, "Pop"),
    (0x05, "Bajos"), (0x06, "Subwoofer"), (0x07, "Suave"), (0x08, "Exterior"),
  ].map { EqPresetInfo(id: "f:\($0.0)", name: $0.1, code: $0.0, gains: nil) }
}

// MARK: - Tramas S40 (mismo formato que lib/device/s40_codec.dart)

enum S40Frames {
  /// Las 10 bandas de la app oficial (y de HigSet-40).
  static let frequencies = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
  static let legacyFrequencies = [60, 250, 1000, 4000, 12000]

  static func frame(cmd: UInt8, data: [UInt8], sn: UInt8) -> Data {
    let len = data.count + 1
    var b: [UInt8] = [0xAA, 0xBB, 0xCC, 0xC0, cmd, UInt8((len >> 8) & 0xFF), UInt8(len & 0xFF), sn]
    b += data
    b += [0xDD, 0xEE, 0xFF]
    return Data(b)
  }

  static func ancMode(_ m: AncModeValue, sn: UInt8 = 0) -> Data {
    frame(cmd: 0x08, data: [0x02, 0x04, UInt8(m.rawValue)], sn: sn)
  }

  static func eqPreset(_ code: Int, sn: UInt8 = 0) -> Data {
    frame(cmd: 0xF2, data: [0x03, 0x00, 0x07, UInt8(code & 0xFF)], sn: sn)
  }

  static func num(_ v: Double) -> String {
    String(format: "%.1f", v)
  }

  static func customEqText(gains: [Double]) -> String {
    let freqs = gains.count == legacyFrequencies.count ? legacyFrequencies : frequencies
    var line = "0.0,0.0,\(gains.count),"
    for (i, g) in gains.enumerated() {
      let f = i < freqs.count ? freqs[i] : 1000
      line += "1,\(num(g)),\(f),1.0,"
    }
    return line + "\n" + line
  }

  static func customEq(gains: [Double], sn: UInt8 = 0) -> Data {
    let ascii = Array(customEqText(gains: gains).utf8)
    let n = ascii.count + 1
    return frame(cmd: 0x12, data: [UInt8((n >> 8) & 0xFF), UInt8(n & 0xFF), 0x01] + ascii, sn: sn)
  }
}

// MARK: - Estado compartido (App Group)

enum SharedState {
  /// SideStore reescribe el id del App Group y lo publica en ALTAppGroups.
  static var groupId: String {
    (Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String])?.first
      ?? "group.com.hayseat.hayseat"
  }

  static var defaults: UserDefaults { UserDefaults(suiteName: groupId) ?? .standard }

  static var ancMode: AncModeValue {
    get { AncModeValue(rawValue: defaults.integer(forKey: "ancMode")) ?? .off }
    set { defaults.set(newValue.rawValue, forKey: "ancMode") }
  }

  static var eqPresetId: String {
    get { defaults.string(forKey: "eqPresetId") ?? "f:0" }
    set { defaults.set(newValue, forKey: "eqPresetId") }
  }

  static var lastDeviceId: String? { defaults.string(forKey: "lastDeviceId") }

  /// Última batería que leyó la app (0-100) y cuándo; nil si no se conoce
  /// o si tiene más de 12 horas.
  static var battery: Int? {
    guard let v = defaults.object(forKey: "battery") as? Int else { return nil }
    let at = defaults.double(forKey: "batteryAt")
    if at > 0, Date().timeIntervalSince1970 - at > 12 * 3600 { return nil }
    return v
  }

  static var customPresets: [CustomPresetDTO] {
    guard let raw = defaults.string(forKey: "customPresets"),
          let data = raw.data(using: .utf8),
          let list = try? JSONDecoder().decode([CustomPresetDTO].self, from: data)
    else { return [] }
    return list
  }

  static var allPresets: [EqPresetInfo] {
    customPresets.map { EqPresetInfo(id: "c:\($0.id)", name: $0.name, code: 0xF0, gains: $0.gains) }
      + EqPresetInfo.factory
  }
}

// MARK: - Envío por BLE (CF00 / CF05). Nunca AE00: es el canal de firmware.

enum S40Error: Error, CustomLocalizedStringResourceConvertible {
  case bluetoothOff, notFound, timeout, unknownPreset

  var localizedStringResource: LocalizedStringResource {
    switch self {
    case .bluetoothOff: return "Bluetooth apagado o sin permiso"
    case .notFound: return "No encontré los Haylou S40"
    case .timeout: return "Los audífonos no respondieron a tiempo"
    case .unknownPreset: return "Preset desconocido"
    }
  }
}

/// Conexión de un solo uso: busca el S40, escribe las tramas y se desconecta.
final class S40Link: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
  static let service = CBUUID(string: "CF00")
  static let writeChar = CBUUID(string: "CF05")

  private var central: CBCentralManager?
  private var peripheral: CBPeripheral?
  private var frames: [Data] = []
  private var continuation: CheckedContinuation<Void, Error>?

  func send(_ frames: [Data], timeout: TimeInterval = 8) async throws {
    self.frames = frames
    try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
      DispatchQueue.main.async {
        self.continuation = c
        self.central = CBCentralManager(delegate: self, queue: .main)
        DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { self.finish(S40Error.timeout) }
      }
    }
  }

  private func finish(_ error: Error?) {
    guard let c = continuation else { return }
    continuation = nil
    if let p = peripheral, let central = central { central.cancelPeripheralConnection(p) }
    central?.stopScan()
    if let e = error { c.resume(throwing: e) } else { c.resume() }
  }

  private func connect(_ p: CBPeripheral) {
    central?.stopScan()
    peripheral = p
    p.delegate = self
    central?.connect(p)
  }

  func centralManagerDidUpdateState(_ c: CBCentralManager) {
    switch c.state {
    case .poweredOn:
      if let p = c.retrieveConnectedPeripherals(withServices: [Self.service]).first {
        connect(p)
      } else if let id = SharedState.lastDeviceId, let uuid = UUID(uuidString: id),
                let p = c.retrievePeripherals(withIdentifiers: [uuid]).first {
        connect(p)
      } else {
        c.scanForPeripherals(withServices: nil)
      }
    case .poweredOff, .unauthorized, .unsupported:
      finish(S40Error.bluetoothOff)
    default:
      break
    }
  }

  func centralManager(_ c: CBCentralManager, didDiscover p: CBPeripheral,
                      advertisementData: [String: Any], rssi: NSNumber) {
    guard let d = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data,
          d.count >= 3, d[d.startIndex] == 0x4C, d[d.startIndex + 1] == 0x53,
          d.dropFirst(2).contains(0x22) else { return }
    connect(p)
  }

  func centralManager(_ c: CBCentralManager, didConnect p: CBPeripheral) {
    p.discoverServices([Self.service])
  }

  func centralManager(_ c: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
    finish(error ?? S40Error.notFound)
  }

  func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
    guard let s = p.services?.first(where: { $0.uuid == Self.service }) else {
      return finish(error ?? S40Error.notFound)
    }
    p.discoverCharacteristics([Self.writeChar], for: s)
  }

  func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
    guard let ch = s.characteristics?.first(where: { $0.uuid == Self.writeChar }) else {
      return finish(error ?? S40Error.notFound)
    }
    // Una trama cada 0,4 s: tras un cambio de ANC el S40 necesita un momento
    // antes de aceptar el EQ. Margen final para que salga antes de desconectar.
    for (i, f) in frames.enumerated() {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.4 * Double(i)) {
        p.writeValue(f, for: ch, type: .withoutResponse)
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4 * Double(frames.count)) { self.finish(nil) }
  }
}
