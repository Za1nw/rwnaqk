import Flutter
import UIKit
import GoogleMaps

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    var mapsApiKey = (Bundle.main.object(forInfoDictionaryKey: "GoogleMapsApiKey") as? String) ?? ""
    if mapsApiKey.isEmpty || mapsApiKey.hasPrefix("$") {
      mapsApiKey = ProcessInfo.processInfo.environment["MAPS_API_KEY_IOS"] ?? ""
    }

    if !mapsApiKey.isEmpty && !mapsApiKey.hasPrefix("$") {
      GMSServices.provideAPIKey(mapsApiKey)
    } else {
      NSLog("[GoogleMaps] WARNING: MAPS_API_KEY_IOS is missing or unexpanded. Set it in ios/Flutter/Local.xcconfig or as an environment variable.")
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
