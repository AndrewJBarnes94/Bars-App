//
//  VenueDetailView.swift
//  FellasBarApp
//

import SwiftUI
import MapKit

struct VenueDetailView: View {
    let venue: Venue
    @EnvironmentObject var store: VenueStore

    /// DB-enriched version of this venue (hours, specials). Falls back to the MapKit venue.
    private var enriched: Venue {
        store.dbMatch(for: venue) ?? venue
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Hero Image — use enriched so imageUrl from DB is available
                HeroImage(venue: enriched)

                VStack(alignment: .leading, spacing: 20) {
                    // Title & Info
                    VenueHeader(venue: venue, isFavorite: store.isFavorite(venue)) {
                        store.toggleFavorite(venue)
                    }

                    // Quick Actions
                    QuickActions(venue: venue)

                    // Description
                    if let desc = enriched.venueDescription, !desc.isEmpty {
                        Text(desc)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    // Only show specials and hours if this venue exists in the DB
                    if store.dbMatch(for: venue) != nil {
                        Divider()

                        SpecialsByDaySection(venue: enriched)

                        Divider()

                        HoursSection(venue: enriched)

                        Divider()
                    }

                    // Map (coordinates from MapKit venue)
                    MapSection(venue: venue)
                }
                .padding()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .ignoresSafeArea(.container, edges: .top)
    }
}

// MARK: - Hero Image
private struct HeroImage: View {
    let venue: Venue

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Background: remote image when available, gradient placeholder otherwise
            if let urlString = venue.imageURL, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    case .empty:
                        ShimmerView()
                    default:
                        heroPlaceholder
                    }
                }
            } else {
                heroPlaceholder
            }

            // Gradient overlay for text readability
            LinearGradient(
                colors: [.clear, .black.opacity(0.5)],
                startPoint: .center,
                endPoint: .bottom
            )

            // Open/Closed badge
            if let isOpen = venue.isOpen {
                HStack {
                    Text(isOpen ? "Open Now" : "Closed")
                        .font(.caption)
                        .fontWeight(.bold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(isOpen ? Color.green : Color.red)
                        .foregroundColor(.white)
                        .cornerRadius(6)
                }
                .padding()
            }
        }
        .frame(maxWidth: .infinity, minHeight: 250, maxHeight: 250)
        .clipped()
    }

    private var heroPlaceholder: some View {
        Rectangle()
            .fill(LinearGradient(
                colors: [Color.orange.opacity(0.3), Color.gray.opacity(0.2)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ))
            .overlay(
                Image(systemName: venue.type.icon)
                    .font(.system(size: 80))
                    .foregroundColor(.white.opacity(0.4))
            )
    }
}

// MARK: - Venue Header
private struct VenueHeader: View {
    let venue: Venue
    let isFavorite: Bool
    let toggleFavorite: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(venue.name)
                        .font(.title)
                        .fontWeight(.bold)

                    HStack(spacing: 8) {
                        Text(venue.type.rawValue)
                            .font(.subheadline)
                            .foregroundColor(.secondary)

                        if let rating = venue.rating {
                            Text("•")
                                .foregroundColor(.secondary)

                            HStack(spacing: 2) {
                                Image(systemName: "star.fill")
                                    .font(.caption)
                                    .foregroundColor(.orange)
                                Text(String(format: "%.1f", rating))
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                if let count = venue.reviewCount {
                                    Text("(\(count))")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }

                        Text("•")
                            .foregroundColor(.secondary)

                        Text(String(format: "%.1f mi", venue.distance))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                Button(action: toggleFavorite) {
                    Image(systemName: isFavorite ? "heart.fill" : "heart")
                        .font(.title2)
                        .foregroundColor(isFavorite ? .red : .gray)
                }
            }

            HStack(spacing: 4) {
                Image(systemName: "mappin")
                    .font(.caption)
                    .foregroundColor(.orange)
                Text(venue.address)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Quick Actions
private struct QuickActions: View {
    let venue: Venue

    private var shareText: String {
        var lines: [String] = []
        lines.append("📍 \(venue.name)")
        lines.append(venue.address)

        let specials = venue.todaysSpecials
        if !specials.isEmpty {
            lines.append("")
            lines.append("Today's Specials:")
            for s in specials {
                var line = "• \(s.name): \(s.description)"
                if let t = s.timeRangeDisplay { line += " (\(t))" }
                lines.append(line)
            }
        }

        if let website = venue.website {
            lines.append("")
            lines.append(website)
        } else {
            // Fall back to Apple Maps link
            let lat = venue.coordinate.latitude
            let lon = venue.coordinate.longitude
            let name = venue.name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            lines.append("")
            lines.append("https://maps.apple.com/?q=\(name)&ll=\(lat),\(lon)")
        }

        return lines.joined(separator: "\n")
    }

    var body: some View {
        HStack(spacing: 0) {
            if let phone = venue.phone {
                ActionButton(icon: "phone.fill", label: "Call") {
                    guard let url = URL(string: "tel:\(phone.filter { $0.isNumber })") else { return }
                    UIApplication.shared.open(url)
                }
            }

            ActionButton(icon: "map.fill", label: "Directions") {
                let mapItem = MKMapItem(placemark: MKPlacemark(coordinate: venue.coordinate))
                mapItem.name = venue.name
                mapItem.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault])
            }

            ShareLink(item: shareText, subject: Text(venue.name)) {
                VStack(spacing: 6) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.title3)
                    Text("Share")
                        .font(.caption2)
                }
                .frame(maxWidth: .infinity)
                .foregroundColor(.orange)
            }

            if let website = venue.website {
                ActionButton(icon: "globe", label: "Website") {
                    guard let url = URL(string: website) else { return }
                    UIApplication.shared.open(url)
                }
            }
        }
        .padding(.vertical, 8)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

private struct ActionButton: View {
    let icon: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.title3)
                Text(label)
                    .font(.caption2)
            }
            .frame(maxWidth: .infinity)
            .foregroundColor(.orange)
        }
    }
}

// MARK: - Specials by Day
private struct SpecialsByDaySection: View {
    let venue: Venue

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Specials")
                .font(.title3)
                .fontWeight(.bold)

            if venue.specials.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "tag")
                        .foregroundColor(.secondary)
                    Text("No specials listed yet")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 8)
            } else {
                let daysWithSpecials = DayOfWeek.allCases.filter { !venue.specials(for: $0).isEmpty }

                ForEach(daysWithSpecials) { day in
                    let daySpecials = venue.specials(for: day)
                    let isToday = day == .today

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(day.rawValue)
                                .font(.subheadline)
                                .fontWeight(isToday ? .bold : .medium)
                                .foregroundColor(isToday ? .orange : .primary)

                            if isToday {
                                Text("Today")
                                    .font(.caption2)
                                    .fontWeight(.bold)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.orange)
                                    .foregroundColor(.white)
                                    .cornerRadius(4)
                            }
                        }

                        ForEach(daySpecials) { special in
                            SpecialRow(special: special, venue: venue)
                        }
                    }

                }
            }
        }
    }
}

private struct SpecialRow: View {
    let special: Special
    let venue: Venue
    @EnvironmentObject var store: VenueStore
    @EnvironmentObject var notificationManager: NotificationManager
    @State private var showToast = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "tag.fill")
                .font(.caption)
                .foregroundColor(.green)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(special.name)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Text(special.description)
                    .font(.caption)
                    .foregroundColor(.secondary)

                if let timeRange = special.timeRangeDisplay {
                    Text(timeRange)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if special.isHappeningNow {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                        Text("Happening Now")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundColor(.green)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.green.opacity(0.12))
                    .clipShape(Capsule())
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 6) {
                if let savings = special.savings {
                    Text("Save $\(String(format: "%.0f", savings))")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.green)
                }

                // Favorite heart
                Button {
                    store.toggleFavoriteSpecial(special, venue: venue)
                } label: {
                    Image(systemName: store.isFavoriteSpecial(special, venue: venue) ? "heart.fill" : "heart")
                        .font(.subheadline)
                        .foregroundColor(store.isFavoriteSpecial(special, venue: venue) ? .red : .gray)
                }

                // Notification bell — only shown for timed specials
                if special.startTime != nil {
                    let isSet = notificationManager.isReminderSet(for: special, venue: venue)
                    Button {
                        if isSet {
                            notificationManager.cancelReminder(for: special, venue: venue)
                        } else {
                            notificationManager.scheduleReminder(for: special, venue: venue)
                            withAnimation {
                                showToast = true
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                withAnimation {
                                    showToast = false
                                }
                            }
                        }
                    } label: {
                        Image(systemName: isSet ? "bell.fill" : "bell")
                            .font(.subheadline)
                            .foregroundColor(isSet ? .orange : .gray)
                    }
                }
            }
        }
        .overlay(alignment: .bottom) {
            if showToast {
                Text("Reminder set!")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.orange)
                    .cornerRadius(8)
                    .offset(y: 28)
                    .transition(.opacity.combined(with: .scale))
            }
        }
    }
}

// MARK: - Hours Section
private struct HoursSection: View {
    let venue: Venue

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Hours")
                .font(.title3)
                .fontWeight(.bold)

            if let hours = venue.hours {
                ForEach(DayOfWeek.allCases) { day in
                    let isToday = day == .today
                    HStack {
                        Text(day.rawValue)
                            .font(.subheadline)
                            .fontWeight(isToday ? .bold : .regular)
                            .foregroundColor(isToday ? .orange : .primary)
                            .frame(width: 100, alignment: .leading)

                        Text(hours[day.rawValue] ?? "Closed")
                            .font(.subheadline)
                            .foregroundColor(
                                hours[day.rawValue] == "Closed"
                                ? .red : .secondary
                            )

                        Spacer()

                        if isToday {
                            Text("Today")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.orange)
                                .foregroundColor(.white)
                                .cornerRadius(4)
                        }
                    }
                }
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "clock")
                        .foregroundColor(.secondary)
                    Text("Hours not available")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 8)
            }
        }
    }
}

// MARK: - Map Section
private struct MapSection: View {
    let venue: Venue

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Location")
                .font(.title3)
                .fontWeight(.bold)

            Map(initialPosition: .region(
                MKCoordinateRegion(
                    center: venue.coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
                )
            )) {
                Marker(venue.name, coordinate: venue.coordinate)
                    .tint(.orange)
            }
            .frame(height: 200)
            .cornerRadius(12)
            .disabled(true)

            Button {
                let mapItem = MKMapItem(placemark: MKPlacemark(coordinate: venue.coordinate))
                mapItem.name = venue.name
                mapItem.openInMaps()
            } label: {
                HStack {
                    Image(systemName: "arrow.triangle.turn.up.right.diamond")
                    Text("Open in Maps")
                }
                .font(.subheadline)
                .fontWeight(.medium)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.orange)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
        }
        .padding(.bottom, 20)
    }
}

#Preview {
    NavigationStack {
        VenueDetailView(venue: Venue.sampleVenues[0])
            .environmentObject(VenueStore())
            .environmentObject(NotificationManager.shared)
    }
}
