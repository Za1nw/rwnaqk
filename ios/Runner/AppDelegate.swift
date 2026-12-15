import CoreLocation
import Flutter
import GoogleMaps
import UIKit
#if canImport(GooglePlaces)
import GooglePlaces
#endif

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private lazy var geocoder = CLGeocoder()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    var mapsApiKey = (Bundle.main.object(forInfoDictionaryKey: "GoogleMapsApiKey") as? String) ?? ""
    if mapsApiKey.isEmpty || mapsApiKey.hasPrefix("$") {
      mapsApiKey = ProcessInfo.processInfo.environment["MAPS_API_KEY_IOS"] ?? ""
    }
    if mapsApiKey.isEmpty || mapsApiKey.hasPrefix("$") {
      mapsApiKey = Self.readBundledEnvValue(forKey: "MAPS_API_KEY_IOS")
        ?? Self.readBundledEnvValue(forKey: "GOOGLE_MAPS_API_KEY")
        ?? ""
    }

    if !mapsApiKey.isEmpty && !mapsApiKey.hasPrefix("$") {
      GMSServices.provideAPIKey(mapsApiKey)
      #if canImport(GooglePlaces)
      GMSPlacesClient.provideAPIKey(mapsApiKey)
      #endif
    } else {
      NSLog("[GoogleMaps] WARNING: MAPS_API_KEY_IOS is missing or unexpanded. Set MAPS_API_KEY_IOS in .env, ios/Flutter/Local.xcconfig, or as an environment variable.")
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private static func readBundledEnvValue(forKey targetKey: String) -> String? {
    guard let envPath = Bundle.main.path(forResource: "flutter_assets/.env", ofType: nil),
          let contents = try? String(contentsOfFile: envPath, encoding: .utf8) else {
      return nil
    }

    for rawLine in contents.components(separatedBy: .newlines) {
      let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
      if line.isEmpty || line.hasPrefix("#") { continue }
      guard let eqIndex = line.firstIndex(of: "=") else { continue }
      let key = line[..<eqIndex].trimmingCharacters(in: .whitespaces)
      guard key == targetKey else { continue }

      var value = line[line.index(after: eqIndex)...]
        .trimmingCharacters(in: .whitespacesAndNewlines)
      if (value.hasPrefix("\"") && value.hasSuffix("\"")) ||
         (value.hasPrefix("'") && value.hasSuffix("'")) {
        value = String(value.dropFirst().dropLast())
      }
      if !value.isEmpty {
        return value
      }
    }
    return nil
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let placesChannel = FlutterMethodChannel(
      name: "com.rwnaqk.app/places",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    placesChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      let args = call.arguments as? [String: Any]
      switch call.method {
      case "searchPlaces":
        let query = (args?["query"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if query.count < 2 {
          result([])
          return
        }
        self.handleSearchPlaces(query: query, result: result)
      case "getPlaceDetails":
        let placeId = (args?["placeId"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let fallbackQuery = (args?["fallbackQuery"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.handleGetPlaceDetails(placeId: placeId, fallbackQuery: fallbackQuery, result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func handleSearchPlaces(query: String, result: @escaping FlutterResult) {
    #if canImport(GooglePlaces)
    let filter = GMSAutocompleteFilter()
    filter.countries = ["YE"]
    GMSPlacesClient.shared().findAutocompletePredictions(
      fromQuery: query,
      filter: filter,
      sessionToken: nil
    ) { [weak self] predictions, error in
      if error == nil, let predictions = predictions, !predictions.isEmpty {
        let mapped: [[String: Any?]] = predictions.map { prediction in
          let primary = prediction.attributedPrimaryText.string
          let secondary = prediction.attributedSecondaryText?.string ?? "اليمن"
          return [
            "title": primary,
            "subtitle": secondary.isEmpty ? "اليمن" : secondary,
            "placeId": prediction.placeID,
            "lat": nil,
            "lng": nil,
          ]
        }
        result(mapped)
        return
      }
      self?.geocodeFallbackList(query: query, result: result)
    }
    #else
    geocodeFallbackList(query: query, result: result)
    #endif
  }

  private func handleGetPlaceDetails(
    placeId: String,
    fallbackQuery: String,
    result: @escaping FlutterResult
  ) {
    #if canImport(GooglePlaces)
    if !placeId.isEmpty {
      let fields: GMSPlaceField = [.coordinate, .formattedAddress]
      GMSPlacesClient.shared().fetchPlace(
        fromPlaceID: placeId,
        placeFields: fields,
        sessionToken: nil
      ) { [weak self] place, error in
        if error == nil, let place = place {
          result([
            "lat": place.coordinate.latitude,
            "lng": place.coordinate.longitude,
            "formattedAddress": place.formattedAddress,
          ])
          return
        }
        self?.geocodeFallbackSingle(query: fallbackQuery, result: result)
      }
      return
    }
    #endif
    geocodeFallbackSingle(query: fallbackQuery, result: result)
  }

  private func geocodeFallbackList(query: String, result: @escaping FlutterResult) {
    geocoder.cancelGeocode()
    geocoder.geocodeAddressString("\(query)، اليمن") { placemarks, _ in
      let mapped: [[String: Any?]] = (placemarks ?? []).compactMap { placemark in
        guard let location = placemark.location else { return nil }
        let title = placemark.name ?? placemark.thoroughfare ?? placemark.locality ?? query
        let parts = [placemark.subLocality, placemark.locality, placemark.administrativeArea, placemark.country]
          .compactMap { $0 }
          .filter { !$0.isEmpty }
        let subtitle = parts.isEmpty ? "اليمن" : parts.joined(separator: " - ")
        return [
          "title": title,
          "subtitle": subtitle,
          "placeId": nil,
          "lat": location.coordinate.latitude,
          "lng": location.coordinate.longitude,
        ]
      }
      result(mapped)
    }
  }

  private func geocodeFallbackSingle(query: String, result: @escaping FlutterResult) {
    guard !query.isEmpty else {
      result(nil)
      return
    }
    geocoder.cancelGeocode()
    geocoder.geocodeAddressString(query) { placemarks, _ in
      guard let placemark = placemarks?.first, let location = placemark.location else {
        result(nil)
        return
      }
      result([
        "lat": location.coordinate.latitude,
        "lng": location.coordinate.longitude,
        "formattedAddress": [placemark.name, placemark.locality, placemark.country]
          .compactMap { $0 }
          .joined(separator: " - "),
      ])
    }
  }
}
