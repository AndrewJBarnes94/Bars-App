//
//  LocationManager.swift
//  FellasBarApp
//

import Foundation
import CoreLocation

@MainActor
class LocationManager: NSObject, ObservableObject {
    @Published var userLocation: CLLocation?
    @Published var locationName: String = "Locating..."
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var locationError: String?

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 200
    }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    func distanceInMiles(to coordinate: CLLocationCoordinate2D) -> Double? {
        guard let userLocation else { return nil }
        let destination = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let meters = userLocation.distance(from: destination)
        return meters / 1609.344
    }

    /// Returns true if the user is within ~50 miles of the Tampa Bay area.
    var isTampaRegion: Bool {
        guard let userLocation else { return false }
        let tampaCenter = CLLocation(latitude: 27.9506, longitude: -82.4572)
        return userLocation.distance(from: tampaCenter) / 1609.344 <= 50
    }

    private func reverseGeocode(_ location: CLLocation) {
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, error in
            Task { @MainActor in
                guard let self else { return }
                if let placemark = placemarks?.first {
                    self.locationName = placemark.subLocality
                        ?? placemark.locality
                        ?? placemark.administrativeArea
                        ?? "Unknown"
                } else {
                    self.locationName = "Unknown"
                }
            }
        }
    }
}

// MARK: - CLLocationManagerDelegate
extension LocationManager: @preconcurrency CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            self.userLocation = location
            self.locationError = nil
            self.reverseGeocode(location)
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorizationStatus = status
            switch status {
            case .authorizedWhenInUse, .authorizedAlways:
                manager.startUpdatingLocation()
                self.locationError = nil
            case .denied, .restricted:
                self.locationError = "Location access denied. Please enable it in Settings."
                self.locationName = "Location Unavailable"
            case .notDetermined:
                break
            @unknown default:
                break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.locationError = error.localizedDescription
        }
    }
}
