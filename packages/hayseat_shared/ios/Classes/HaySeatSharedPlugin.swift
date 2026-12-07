import Flutter
import UIKit
import WidgetKit

/// Lee y escribe el App Group que comparten la app y el widget.
public class HaySeatSharedPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "hayseat/shared", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(HaySeatSharedPlugin(), channel: channel)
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
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
