//
//  VenueStore.swift
//  FellasBarApp
//

import Foundation
import SwiftUI
import MapKit

@MainActor
class VenueStore: ObservableObject {
    @Published var venues: [Venue] = []
    @Published var dbVenues: [Venue] = []
    @Published var favoriteNames: Set<String> = []
    @Published var favoriteSpecialKeys: Set<String> = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let favoritesKey = "favoriteVenueNames"
    private let favoriteSpecialsKey = "favoriteSpecialKeys"
    private var lastKnownLocation: CLLocationCoordinate2D?
    private var dbVenuesCachedAt: Date?
    private let dbCacheDuration: TimeInterval = 300 // 5 minutes

    init() {
        loadFavorites()
        loadFavoriteSpecials()
    }

    private func distanceInMiles(to coordinate: CLLocationCoordinate2D) -> Double? {
        guard let userLocation = lastKnownLocation else { return nil }
        let from = CLLocation(latitude: userLocation.latitude, longitude: userLocation.longitude)
        let to = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        return from.distance(from: to) / 1609.34
    }

    // MARK: - DB Venue Cache

    func fetchDBVenues(force: Bool = false) async {
        let now = Date()
        if !force,
           let cachedAt = dbVenuesCachedAt,
           now.timeIntervalSince(cachedAt) < dbCacheDuration,
           !dbVenues.isEmpty {
            mergeDBVenuesIntoList()
            return
        }
        do {
            dbVenues = try await APIService.shared.fetchAllVenues()
            dbVenuesCachedAt = now
            // If MapKit already finished, merge in any DB-only venues now
            mergeDBVenuesIntoList()
        } catch {
            // DB unavailable — hours/specials simply won't be shown
        }
    }

    private func mergeDBVenuesIntoList() {
        guard !venues.isEmpty else { return }
        var didAdd = false
        for var dbVenue in dbVenues {
            let dbName = dbVenue.name.lowercased()
            if let matchIndex = venues.firstIndex(where: {
                let n = $0.name.lowercased()
                return n == dbName || n.contains(dbName) || dbName.contains(n)
            }) {
                venues[matchIndex].specials          = dbVenue.specials
                venues[matchIndex].imageURL          = dbVenue.imageURL
                venues[matchIndex].hours             = dbVenue.hours             ?? venues[matchIndex].hours
                venues[matchIndex].isOpen            = dbVenue.isOpen            ?? venues[matchIndex].isOpen
                venues[matchIndex].rating            = dbVenue.rating            ?? venues[matchIndex].rating
                venues[matchIndex].reviewCount       = dbVenue.reviewCount       ?? venues[matchIndex].reviewCount
                venues[matchIndex].phone             = dbVenue.phone             ?? venues[matchIndex].phone
                venues[matchIndex].website           = dbVenue.website           ?? venues[matchIndex].website
                venues[matchIndex].venueDescription  = dbVenue.venueDescription  ?? venues[matchIndex].venueDescription
            } else {
                if dbVenue.coordinate.latitude != 0 || dbVenue.coordinate.longitude != 0,
                   let dist = distanceInMiles(to: dbVenue.coordinate) {
                    dbVenue.distance = dist
                }
                venues.append(dbVenue)
                didAdd = true
            }
        }
        if didAdd {
            venues.sort { $0.distance < $1.distance }
        }
    }

    /// Returns the best DB match for a MapKit venue by name (case-insensitive contains).
    func dbMatch(for venue: Venue) -> Venue? {
        let name = venue.name.lowercased()
        return dbVenues.first {
            let dbName = $0.name.lowercased()
            return dbName == name || dbName.contains(name) || name.contains(dbName)
        }
    }

    // MARK: - Nearby Venue Fetching

    func fetchNearbyVenues(near location: CLLocationCoordinate2D, locationManager: LocationManager, radiusMiles: Double = 3.0, force: Bool = false) async {
        guard !isLoading || force else { return }
        isLoading = true
        errorMessage = nil
        lastKnownLocation = location

        let searchRadius: CLLocationDistance = radiusMiles * 1609.34

        let results: [(VenueType, [MKMapItem])] = await withTaskGroup(
            of: (VenueType, [MKMapItem]).self
        ) { group in
            for type in VenueType.allCases {
                group.addTask {
                    let request = MKLocalSearch.Request()
                    request.naturalLanguageQuery = type.searchQuery
                    request.region = MKCoordinateRegion(
                        center: location,
                        latitudinalMeters: searchRadius,
                        longitudinalMeters: searchRadius
                    )
                    let search = MKLocalSearch(request: request)
                    do {
                        let response = try await search.start()
                        return (type, response.mapItems)
                    } catch {
                        return (type, [])
                    }
                }
            }
            var collected: [(VenueType, [MKMapItem])] = []
            for await result in group {
                collected.append(result)
            }
            return collected
        }

        // Flatten and deduplicate
        var seen = Set<String>()
        var allVenues: [Venue] = []

        for (type, mapItems) in results {
            for item in mapItems {
                let name = item.name ?? "Unknown"
                let lat = (item.placemark.coordinate.latitude * 1000).rounded() / 1000
                let lon = (item.placemark.coordinate.longitude * 1000).rounded() / 1000
                let key = "\(name.lowercased())_\(lat)_\(lon)"

                guard !seen.contains(key) else { continue }
                seen.insert(key)

                let fromLoc = CLLocation(latitude: location.latitude, longitude: location.longitude)
                let toLoc = CLLocation(latitude: item.placemark.coordinate.latitude, longitude: item.placemark.coordinate.longitude)
                let dist = fromLoc.distance(from: toLoc) / 1609.34
                let venue = Venue.from(mapItem: item, type: type, distanceMiles: dist)
                allVenues.append(venue)
            }
        }

        // Merge DB specials into matched MapKit venues; add DB-only venues
        for var dbVenue in dbVenues {
            let dbName = dbVenue.name.lowercased()
            if let matchIndex = allVenues.firstIndex(where: {
                let n = $0.name.lowercased()
                return n == dbName || n.contains(dbName) || dbName.contains(n)
            }) {
                allVenues[matchIndex].specials         = dbVenue.specials
                allVenues[matchIndex].imageURL         = dbVenue.imageURL
                allVenues[matchIndex].hours            = dbVenue.hours            ?? allVenues[matchIndex].hours
                allVenues[matchIndex].isOpen           = dbVenue.isOpen           ?? allVenues[matchIndex].isOpen
                allVenues[matchIndex].rating           = dbVenue.rating           ?? allVenues[matchIndex].rating
                allVenues[matchIndex].reviewCount      = dbVenue.reviewCount      ?? allVenues[matchIndex].reviewCount
                allVenues[matchIndex].phone            = dbVenue.phone            ?? allVenues[matchIndex].phone
                allVenues[matchIndex].website          = dbVenue.website          ?? allVenues[matchIndex].website
                allVenues[matchIndex].venueDescription = dbVenue.venueDescription ?? allVenues[matchIndex].venueDescription
            } else {
                if dbVenue.coordinate.latitude != 0 || dbVenue.coordinate.longitude != 0,
                   let dist = distanceInMiles(to: dbVenue.coordinate) {
                    dbVenue.distance = dist
                }
                allVenues.append(dbVenue)
            }
        }

        if allVenues.isEmpty {
            errorMessage = "Could not load nearby venues. Pull to retry."
            if venues.isEmpty {
                venues = Venue.sampleVenues
            }
        } else {
            allVenues.sort { $0.distance < $1.distance }
            venues = allVenues
        }

        isLoading = false
    }

    // MARK: - Favorites

    func isFavorite(_ venue: Venue) -> Bool {
        favoriteNames.contains(venue.name)
    }

    func toggleFavorite(_ venue: Venue) {
        if favoriteNames.contains(venue.name) {
            favoriteNames.remove(venue.name)
        } else {
            favoriteNames.insert(venue.name)
        }
        saveFavorites()
    }

    var favoriteVenues: [Venue] {
        venues.filter { favoriteNames.contains($0.name) }
    }

    // MARK: - Special Favorites

    func specialKey(_ special: Special, venue: Venue) -> String {
        if let id = special.serverId {
            return "sid_\(id)"
        }
        return "\(venue.name.lowercased())|\(special.name.lowercased())|\(special.dayOfWeek.lowercased())"
    }

    func isFavoriteSpecial(_ special: Special, venue: Venue) -> Bool {
        favoriteSpecialKeys.contains(specialKey(special, venue: venue))
    }

    func toggleFavoriteSpecial(_ special: Special, venue: Venue) {
        let key = specialKey(special, venue: venue)
        if favoriteSpecialKeys.contains(key) {
            favoriteSpecialKeys.remove(key)
        } else {
            favoriteSpecialKeys.insert(key)
        }
        saveFavoriteSpecials()
    }

    var favoriteSpecialPairs: [(special: Special, venue: Venue)] {
        venues.flatMap { venue in
            venue.specials
                .filter { isFavoriteSpecial($0, venue: venue) }
                .map { ($0, venue) }
        }
    }

    // MARK: - Filtering

    func filteredVenues(search: String, category: VenueType?, day: DayOfWeek) -> [Venue] {
        var result = venues

        if let category {
            result = result.filter { $0.type == category }
        }

        if !search.isEmpty {
            result = result.filter {
                $0.name.localizedCaseInsensitiveContains(search) ||
                $0.type.rawValue.localizedCaseInsensitiveContains(search) ||
                $0.specials(for: day).contains { special in
                    special.name.localizedCaseInsensitiveContains(search) ||
                    special.description.localizedCaseInsensitiveContains(search)
                }
            }
        }

        return result
    }

    // MARK: - Persistence

    private func saveFavorites() {
        UserDefaults.standard.set(Array(favoriteNames), forKey: favoritesKey)
    }

    private func loadFavorites() {
        guard let names = UserDefaults.standard.stringArray(forKey: favoritesKey) else { return }
        favoriteNames = Set(names)
    }

    private func saveFavoriteSpecials() {
        UserDefaults.standard.set(Array(favoriteSpecialKeys), forKey: favoriteSpecialsKey)
    }

    private func loadFavoriteSpecials() {
        guard let keys = UserDefaults.standard.stringArray(forKey: favoriteSpecialsKey) else { return }
        favoriteSpecialKeys = Set(keys)
    }
}
