//
//  VQPrayerLocation.swift
//  VideoQuran
//
//  Salah times from where the user actually is (a desert camp, the road to Makkah), not only from a
//  listed city.
//
//  "Use My Location" asks for a fresh position (about 1 km, plenty for prayer times) and saves its
//  exact coordinates. It runs only when tapped: someone on the move taps it again.
//
//  Everything lands in the one prayer setting (VQKhatmahStore.prayer), which Prayer Times, both
//  widgets, Reading Plan reminders and Before Sleep (after Isha) all read.
//  Android: ReelsPrayerLocation.
//

import CoreLocation
import Foundation

@MainActor
final class VQPrayerLocation: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = VQPrayerLocation()

    private static let fixTimeout: Duration = .seconds(15)
    private static let fromDeviceKey = "vq.prayer.fromDevice"

    /// True when the saved place came from the phone's location rather than the city list.
    @Published private(set) var fromDevice: Bool
    @Published private(set) var isWorking = false
    @Published private(set) var failed = false

    private let manager = CLLocationManager()
    private var pending: CheckedContinuation<CLLocation?, Never>?
    private var requestID = 0

    override private init() {
        fromDevice = UserDefaults.standard.bool(forKey: Self.fromDeviceKey)
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    var isAuthorized: Bool {
        [.authorizedWhenInUse, .authorizedAlways].contains(manager.authorizationStatus)
    }

    // MARK: Actions

    /// Gets a fresh position and saves it. Returns the place label, or nil (no permission / no fix).
    @discardableResult
    func detect() async -> String? {
        guard let location = await currentLocation() else { return nil }
        return await apply(location)
    }

    /// A city picked from the list replaces the detected place.
    func cityChosenManually() {
        fromDevice = false
        UserDefaults.standard.set(false, forKey: Self.fromDeviceKey)
    }

    // MARK: Labels

    /// "Mecca", or "23.90°N, 39.10°E" where the phone has no name for the place (open desert, sea).
    nonisolated static func placeLabel(name: String?, latitude: Double, longitude: Double) -> String {
        if let name, !name.trimmingCharacters(in: .whitespaces).isEmpty { return name }
        return coordinatesLabel(latitude: latitude, longitude: longitude)
    }

    nonisolated static func coordinatesLabel(latitude: Double, longitude: Double) -> String {
        String(format: "%.2f°%@, %.2f°%@", abs(latitude), latitude >= 0 ? "N" : "S", abs(longitude), longitude >= 0 ? "E" : "W")
    }

    // MARK: Private

    private func apply(_ location: CLLocation) async -> String {
        // Named in the app's language (the system locale can differ).
        let language = Bundle.main.preferredLocalizations.first ?? "en"
        let placemark = try? await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: Locale(identifier: language)).first
        let label = Self.placeLabel(
            name: placemark?.locality ?? placemark?.administrativeArea,
            latitude: location.coordinate.latitude, longitude: location.coordinate.longitude
        )
        VQKhatmahStore.shared.setDetectedLocation(location, placeName: label)
        fromDevice = true
        UserDefaults.standard.set(true, forKey: Self.fromDeviceKey)
        return label
    }

    private func currentLocation() async -> CLLocation? {
        guard pending == nil else { return nil }
        failed = false
        isWorking = true
        requestID += 1
        let id = requestID
        let location = await withCheckedContinuation { (continuation: CheckedContinuation<CLLocation?, Never>) in
            pending = continuation
            switch manager.authorizationStatus {
            case .notDetermined: manager.requestWhenInUseAuthorization()
            case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
            default: finish(nil)
            }
            Task { @MainActor in
                try? await Task.sleep(for: Self.fixTimeout)
                if self.requestID == id { self.finish(nil) }
            }
        }
        isWorking = false
        failed = location == nil
        return location
    }

    private func finish(_ location: CLLocation?) {
        pending?.resume(returning: location)
        pending = nil
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard pending != nil else { return }
            switch manager.authorizationStatus {
            case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
            case .denied, .restricted: finish(nil)
            default: break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let location = locations.last
        Task { @MainActor in finish(location) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in finish(nil) }
    }
}
