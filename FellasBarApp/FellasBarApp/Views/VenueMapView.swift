//
//  VenueMapView.swift
//  FellasBarApp
//

import SwiftUI
import MapKit

struct VenueMapView: View {
    let venues: [Venue]
    let selectedDay: DayOfWeek
    var userLocation: CLLocationCoordinate2D? = nil
    var radiusMiles: Double = 3.0

    @State private var selectedVenueID: UUID?
    @State private var position: MapCameraPosition = .automatic

    private var selectedVenue: Venue? {
        guard let id = selectedVenueID else { return nil }
        return venues.first { $0.id == id }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Map(position: $position, selection: $selectedVenueID) {
                // User location dot
                UserAnnotation()

                ForEach(venues) { venue in
                    Marker(venue.name, systemImage: venue.type.icon, coordinate: venue.coordinate)
                        .tint(venue.isOpen == false ? .gray : .orange)
                        .tag(venue.id)
                }
            }
            .mapStyle(.standard)
            .mapControls {
                MapCompass()
                MapUserLocationButton()
            }
            .onAppear {
                if let center = userLocation {
                    let meters = radiusMiles * 1609.34 * 2.2 // slight padding
                    position = .region(MKCoordinateRegion(
                        center: center,
                        latitudinalMeters: meters,
                        longitudinalMeters: meters
                    ))
                }
            }

            if let venue = selectedVenue {
                VenueMapCard(venue: venue, selectedDay: selectedDay) {
                    withAnimation {
                        selectedVenueID = nil
                    }
                }
                .padding()
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: selectedVenueID)
    }
}

// MARK: - Map Card
struct VenueMapCard: View {
    let venue: Venue
    let selectedDay: DayOfWeek
    let onDismiss: () -> Void
    @EnvironmentObject var store: VenueStore

    var body: some View {
        NavigationLink(destination: VenueDetailView(venue: venue)) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(venue.name)
                            .font(.headline)
                            .foregroundColor(.primary)

                        HStack(spacing: 6) {
                            Text(venue.type.rawValue)
                                .font(.caption)
                                .foregroundColor(.secondary)
                            if let rating = venue.rating {
                                Text("•")
                                    .foregroundColor(.secondary)
                                HStack(spacing: 2) {
                                    Image(systemName: "star.fill")
                                        .font(.caption2)
                                        .foregroundColor(.orange)
                                    Text(String(format: "%.1f", rating))
                                        .font(.caption)
                                        .fontWeight(.medium)
                                        .foregroundColor(.primary)
                                }
                            }
                            Text("•")
                                .foregroundColor(.secondary)
                            Text(String(format: "%.1f mi", venue.distance))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    Spacer()

                    VStack(spacing: 8) {
                        Button {
                            store.toggleFavorite(venue)
                        } label: {
                            Image(systemName: store.isFavorite(venue) ? "heart.fill" : "heart")
                                .foregroundColor(store.isFavorite(venue) ? .red : .gray)
                        }

                        Button(action: onDismiss) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.gray)
                        }
                    }
                }

                let daySpecials = venue.specials(for: selectedDay)
                if !daySpecials.isEmpty {
                    ForEach(daySpecials.prefix(2)) { special in
                        HStack {
                            Image(systemName: "tag.fill")
                                .font(.caption2)
                                .foregroundColor(.green)
                            Text(special.name)
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundColor(.primary)
                            Text("- \(special.description)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }
                }

                if let isOpen = venue.isOpen {
                    Text(isOpen ? "Open Now" : "Closed")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(isOpen ? .green : .red)
                }
            }
            .padding()
            .background(Color(.systemBackground))
            .cornerRadius(16)
            .shadow(color: .black.opacity(0.15), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack {
        VenueMapView(venues: Venue.sampleVenues, selectedDay: .today)
            .environmentObject(VenueStore())
    }
}
