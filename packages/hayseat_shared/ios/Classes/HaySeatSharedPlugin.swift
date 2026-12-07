import AVFoundation
import Flutter
import UIKit
import WidgetKit

/// Puente con el App Group del widget y "modo mantener EQ".
public class HaySeatSharedPlugin: NSObject, FlutterPlugin {
  private let channel: FlutterMethodChannel
  private var player: AVAudioPlayer?
  private var pollTimer: Timer?
  private var otherPlaying = false

  init(channel: FlutterMethodChannel) {
    self.channel = channel
    super.init()
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "hayseat/shared", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(HaySeatSharedPlugin(channel: channel), channel: channel)
  }

  /// SideStore/AltStore reescribe el id del App Group y lo deja en ALTAppGroups.
  static var defaults: UserDefaults {
    let groups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String]
    let id = groups?.first ?? "group.com.hayseat.hayseat"
    return UserDefaults(suiteName: id) ?? .standard
  }

  static let keys = ["ancMode", "eqPresetId", "customPresets", "lastDeviceId"]

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let d = HaySeatSharedPlugin.defaults
    switch call.method {
    case "push":
      if let args = call.arguments as? [String: Any] {
        for (k, v) in args {
          if v is NSNull { d.removeObject(forKey: k) } else { d.set(v, forKey: k) }
        }
      }
      WidgetCenter.shared.reloadAllTimelines()
      if #available(iOS 18.0, *) { ControlCenter.shared.reloadAllControls() }
      result(nil)
    case "pull":
      var out: [String: Any] = [:]
      for k in HaySeatSharedPlugin.keys {
        if let v = d.object(forKey: k) { out[k] = v }
      }
      result(out)
    case "setKeepAlive":
      if (call.arguments as? Bool) == true { startKeepAlive() } else { stopKeepAlive() }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Mantener EQ
  // Reproduce silencio mezclado con otras apps: la app sigue viva en segundo
  // plano y el enlace de audio con los audífonos no se suspende al pausar.
  // Además avisa a Dart cuando otra app empieza a sonar, para reenviar el EQ.

  private func startKeepAlive() {
    let s = AVAudioSession.sharedInstance()
    try? s.setCategory(.playback, mode: .default, options: [.mixWithOthers])
    try? s.setActive(true)
    if player == nil {
      player = try? AVAudioPlayer(data: HaySeatSharedPlugin.silentWav())
      player?.numberOfLoops = -1
    }
    player?.play()
    otherPlaying = s.isOtherAudioPlaying
    pollTimer?.invalidate()
    pollTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.poll() }
    NotificationCenter.default.removeObserver(self)
    NotificationCenter.default.addObserver(
      self, selector: #selector(interrupted(_:)),
      name: AVAudioSession.interruptionNotification, object: nil)
  }

  private func stopKeepAlive() {
    pollTimer?.invalidate()
    pollTimer = nil
    player?.stop()
    NotificationCenter.default.removeObserver(self)
    try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
  }

  private func poll() {
    let now = AVAudioSession.sharedInstance().isOtherAudioPlaying
    if now && !otherPlaying { channel.invokeMethod("audioStarted", arguments: nil) }
    otherPlaying = now
    if player?.isPlaying == false { player?.play() }
  }

  @objc private func interrupted(_ n: Notification) {
    guard let raw = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
          AVAudioSession.InterruptionType(rawValue: raw) == .ended else { return }
    try? AVAudioSession.sharedInstance().setActive(true)
    player?.play()
    channel.invokeMethod("audioStarted", arguments: nil)
  }

  /// 1 s de silencio, PCM 16 bits mono 8 kHz.
  static func silentWav() -> Data {
    let rate: UInt32 = 8000
    let samples = Int(rate)
    let dataSize = UInt32(samples * 2)
    var d = Data()
    func u32(_ v: UInt32) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 4)) }
    func u16(_ v: UInt16) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 2)) }
    d.append("RIFF".data(using: .ascii)!); u32(36 + dataSize)
    d.append("WAVE".data(using: .ascii)!)
    d.append("fmt ".data(using: .ascii)!); u32(16); u16(1); u16(1); u32(rate); u32(rate * 2); u16(2); u16(16)
    d.append("data".data(using: .ascii)!); u32(dataSize)
    d.append(Data(count: Int(dataSize)))
    return d
  }
}
