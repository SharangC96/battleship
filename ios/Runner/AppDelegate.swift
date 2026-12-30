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

    let prefsChannel = FlutterMethodChannel(
      name: "com.battleship/preferences",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    prefsChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "getSavedName":
        result(UserDefaults.standard.string(forKey: "player_name"))
      case "saveName":
        if let args = call.arguments as? [String: Any],
           let name = (args["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
           !name.isEmpty {
          UserDefaults.standard.set(name, forKey: "player_name")
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
