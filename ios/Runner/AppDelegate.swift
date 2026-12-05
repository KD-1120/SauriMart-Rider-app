import Flutter
import UIKit
import GoogleMaps
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// Turn-by-turn Live Activity (Lock Screen and Dynamic Island).
  private var guidanceActivity: GuidanceLiveActivityController?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let key = Bundle.main.object(forInfoDictionaryKey: "GoogleNavigationKey") as? String, !key.isEmpty, !key.hasPrefix("$(") {
      GMSServices.provideAPIKey(key)
    }
    // Lets flutter_local_notifications and firebase_messaging receive
    // foreground presentation and tap callbacks (FlutterAppDelegate forwards them).
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SauriMartStorage") {
      registerStorageChannel(registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SauriMartLiveActivity") {
      guidanceActivity = GuidanceLiveActivityController(messenger: registrar.messenger())
    }
  }

  /// Free space for offline region downloads (lib/services/device_storage.dart).
  /// "Important usage" capacity counts space iOS can reclaim for user-initiated
  /// downloads, which is what Files and Settings report.
  private func registerStorageChannel(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "saurimart/storage", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "freeBytes" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let args = call.arguments as? [String: Any],
            let path = args["path"] as? String, !path.isEmpty else {
        result(FlutterError(code: "BAD_PATH", message: "A directory path is required", details: nil))
        return
      }
      do {
        let values = try URL(fileURLWithPath: path).resourceValues(forKeys: [
          .volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey,
        ])
        if let important = values.volumeAvailableCapacityForImportantUsage {
          result(NSNumber(value: important))
        } else if let available = values.volumeAvailableCapacity {
          result(NSNumber(value: available))
        } else {
          result(FlutterError(code: "UNAVAILABLE", message: "Capacity unknown", details: nil))
        }
      } catch {
        result(FlutterError(code: "UNAVAILABLE", message: error.localizedDescription, details: nil))
      }
    }
  }
}
