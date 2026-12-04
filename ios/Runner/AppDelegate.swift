import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "StockLensDevice") {
      DeviceChannel.register(messenger: registrar.messenger())
    }
  }
}

/// Same contract as MainActivity.kt on Android ("stocklens/device").
/// iOS exposes no battery temperature and no thermal headroom: both return nil.
/// Not compiled yet: needs a Mac (see PROGRESO.md, "Pendiente iOS").
enum DeviceChannel {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "stocklens/device", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "getDeviceInfo":
        result([
          "manufacturer": "Apple",
          "model": machineIdentifier(),
          "release": UIDevice.current.systemVersion,
          "soc": "",
          "abis": ["arm64"],
        ])
      case "getThermalStatus":
        result(thermalLevel(ProcessInfo.processInfo.thermalState))
      case "getBatteryTemperature", "getThermalHeadroom":
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Maps ProcessInfo.ThermalState onto the Android PowerManager scale used in Dart.
  static func thermalLevel(_ state: ProcessInfo.ThermalState) -> Int {
    switch state {
    case .nominal: return 0
    case .fair: return 1
    case .serious: return 3
    case .critical: return 4
    @unknown default: return -1
    }
  }

  static func machineIdentifier() -> String {
    var info = utsname()
    uname(&info)
    let mirror = Mirror(reflecting: info.machine)
    return mirror.children.reduce("") { id, element in
      guard let value = element.value as? Int8, value != 0 else { return id }
      return id + String(UnicodeScalar(UInt8(value)))
    }
  }
}
