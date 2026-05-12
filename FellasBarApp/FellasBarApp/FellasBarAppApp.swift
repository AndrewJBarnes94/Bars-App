//
//  FellasBarAppApp.swift
//  FellasBarApp
//
//  Created by AJ Barnes on 1/22/26.
//

import SwiftUI

@main
struct FellasBarAppApp: App {
    @StateObject private var venueStore = VenueStore()
    @StateObject private var locationManager = LocationManager()
    @StateObject private var notificationManager = NotificationManager.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(venueStore)
                .environmentObject(locationManager)
                .environmentObject(notificationManager)
                .task {
                    locationManager.requestPermission()
                    await notificationManager.requestPermission()
                    await venueStore.fetchDBVenues()
                }
                .onReceive(locationManager.$userLocation) { location in
                    // Only auto-fetch on the initial load. After venues are populated
                    // all fetches are driven explicitly (custom location, radius change, etc.)
                    // so GPS updates don't overwrite the user's chosen location.
                    guard let location, venueStore.venues.isEmpty else { return }
                    Task {
                        await venueStore.fetchNearbyVenues(
                            near: location.coordinate,
                            locationManager: locationManager
                        )
                    }
                }
        }
    }
}
