//
//  PrayerLocationService.swift
//  SalahTimes
//

import CoreLocation
import Foundation
import Observation

struct DetectedPlace: Equatable {
    let name: String
    let latitude: Double
    let longitude: Double
    let timeZoneId: String
    let suggestedMethod: PrayerCalcMethod
}

@Observable
final class PrayerLocationService: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()

    var isDetecting = false
    var authorizationStatus: CLAuthorizationStatus
    private var pendingContinuation: CheckedContinuation<DetectedPlace?, Never>?

    override init() {
        self.authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    var hasLocationPermission: Bool {
        authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
    }

    static func coordinatesLabel(latitude: Double, longitude: Double) -> String {
        let ns = latitude >= 0 ? "N" : "S"
        let ew = longitude >= 0 ? "E" : "W"
        return String(format: "%.2f°%@, %.2f°%@", abs(latitude), ns, abs(longitude), ew)
    }

    @MainActor
    func detectCurrentPlace() async -> DetectedPlace? {
        guard !isDetecting else { return nil }
        isDetecting = true
        defer { isDetecting = false }

        if authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
            // Wait briefly for user prompt
            for _ in 0 ..< 60 {
                try? await Task.sleep(for: .milliseconds(250))
                if authorizationStatus != .notDetermined { break }
            }
        }

        guard hasLocationPermission else { return nil }

        return await withCheckedContinuation { continuation in
            self.pendingContinuation = continuation
            manager.requestLocation()
        }
    }

    func searchCityOnline(query: String, locale: Locale = .current) async -> DetectedPlace? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return await withCheckedContinuation { continuation in
            geocoder.geocodeAddressString(trimmed, in: nil, preferredLocale: locale) { placemarks, _ in
                guard let placemark = placemarks?.first,
                      let loc = placemark.location else {
                    continuation.resume(returning: nil)
                    return
                }
                let tzId = placemark.timeZone?.identifier ?? TimeZone.current.identifier
                let parts = [placemark.locality ?? placemark.administrativeArea ?? placemark.name, placemark.country]
                    .compactMap { $0 }
                let label = parts.isEmpty ? trimmed : Array(NSOrderedSet(array: parts)).compactMap { $0 as? String }.joined(separator: ", ")
                let place = DetectedPlace(
                    name: label,
                    latitude: loc.coordinate.latitude,
                    longitude: loc.coordinate.longitude,
                    timeZoneId: tzId,
                    suggestedMethod: PrayerTimeCalculator.suggestCalcMethod(
                        latitude: loc.coordinate.latitude,
                        longitude: loc.coordinate.longitude,
                        timeZoneId: tzId
                    )
                )
                continuation.resume(returning: place)
            }
        }
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else {
            finishPending(with: nil)
            return
        }
        let lat = location.coordinate.latitude
        let lon = location.coordinate.longitude
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, _ in
            let placemark = placemarks?.first
            let name = placemark?.locality
                ?? placemark?.subAdministrativeArea
                ?? placemark?.administrativeArea
                ?? Self.coordinatesLabel(latitude: lat, longitude: lon)
            let tzId = placemark?.timeZone?.identifier ?? TimeZone.current.identifier
            let place = DetectedPlace(
                name: name,
                latitude: lat,
                longitude: lon,
                timeZoneId: tzId,
                suggestedMethod: PrayerTimeCalculator.suggestCalcMethod(
                    latitude: lat,
                    longitude: lon,
                    timeZoneId: tzId
                )
            )
            self?.finishPending(with: place)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finishPending(with: nil)
    }

    private func finishPending(with place: DetectedPlace?) {
        let cont = pendingContinuation
        pendingContinuation = nil
        cont?.resume(returning: place)
    }
}
