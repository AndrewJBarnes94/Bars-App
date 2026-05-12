//
//  FavoritesView.swift
//  FellasBarApp
//

import SwiftUI

enum FavTab: String, CaseIterable {
    case venues = "Venues"
    case specials = "Specials"
}

struct FavoritesView: View {
    @EnvironmentObject var store: VenueStore
    @State private var selectedTab: FavTab = .venues

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Segmented picker
                Picker("", selection: $selectedTab) {
                    ForEach(FavTab.allCases, id: \.self) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 12)
                .background(Color(.systemGroupedBackground))

                Group {
                    if selectedTab == .venues {
                        if store.favoriteVenues.isEmpty {
                            EmptyFavoritesView(tab: .venues)
                        } else {
                            ScrollView {
                                LazyVStack(spacing: 16) {
                                    ForEach(store.favoriteVenues) { venue in
                                        NavigationLink(destination: VenueDetailView(venue: venue)) {
                                            FavoriteVenueRow(venue: venue)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding()
                            }
                        }
                    } else {
                        if store.favoriteSpecialPairs.isEmpty {
                            EmptyFavoritesView(tab: .specials)
                        } else {
                            ScrollView {
                                LazyVStack(spacing: 16) {
                                    ForEach(store.favoriteSpecialPairs, id: \.special.id) { pair in
                                        NavigationLink(destination: VenueDetailView(venue: pair.venue)) {
                                            FavoriteSpecialRow(special: pair.special, venue: pair.venue)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding()
                            }
                        }
                    }
                }
            }
            .navigationTitle("Favorites")
            .background(Color(.systemGroupedBackground))
        }
    }
}

// MARK: - Favorite Venue Row
struct FavoriteVenueRow: View {
    let venue: Venue
    @EnvironmentObject var store: VenueStore

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.orange.opacity(0.15))
                    .frame(width: 60, height: 60)
                Image(systemName: venue.type.icon)
                    .font(.title2)
                    .foregroundColor(.orange)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(venue.name)
                    .font(.headline)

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
                        }
                    }
                    Text("•")
                        .foregroundColor(.secondary)
                    Text(String(format: "%.1f mi", venue.distance))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if venue.hasActiveSpecials {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                        Text("Happening Now")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.green)
                    }
                } else {
                    let count = venue.todaysSpecials.count
                    if count > 0 {
                        Text("\(count) special\(count == 1 ? "" : "s") today")
                            .font(.caption)
                            .foregroundColor(.green)
                            .fontWeight(.medium)
                    }
                }
            }

            Spacer()

            Button {
                withAnimation {
                    store.toggleFavorite(venue)
                }
            } label: {
                Image(systemName: "heart.fill")
                    .foregroundColor(.red)
                    .font(.title3)
            }

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
}

// MARK: - Favorite Special Row
struct FavoriteSpecialRow: View {
    let special: Special
    let venue: Venue
    @EnvironmentObject var store: VenueStore

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.green.opacity(0.12))
                    .frame(width: 60, height: 60)
                Image(systemName: "tag.fill")
                    .font(.title2)
                    .foregroundColor(.green)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(special.name)
                    .font(.headline)
                    .foregroundColor(.primary)

                Text(venue.name)
                    .font(.subheadline)
                    .foregroundColor(.orange)

                HStack(spacing: 6) {
                    Text(special.dayOfWeek)
                        .font(.caption)
                        .foregroundColor(.secondary)

                    if let timeRange = special.timeRangeDisplay {
                        Text("·")
                            .foregroundColor(.secondary)
                        Text(timeRange)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                if special.isHappeningNow {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                        Text("Happening Now")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.green)
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 6) {
                Button {
                    withAnimation {
                        store.toggleFavoriteSpecial(special, venue: venue)
                    }
                } label: {
                    Image(systemName: "heart.fill")
                        .foregroundColor(.red)
                        .font(.title3)
                }

                if let savings = special.savings {
                    Text("Save $\(String(format: "%.0f", savings))")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(.green)
                }
            }

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
}

// MARK: - Empty State
struct EmptyFavoritesView: View {
    let tab: FavTab

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: tab == .venues ? "heart.slash" : "tag.slash")
                .font(.system(size: 60))
                .foregroundColor(.gray.opacity(0.5))

            Text(tab == .venues ? "No Favorite Venues" : "No Favorite Specials")
                .font(.title2)
                .fontWeight(.bold)

            Text(tab == .venues
                 ? "Tap the heart on any venue to save it here for quick access."
                 : "Tap the heart on any special to save it here for quick access.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    FavoritesView()
        .environmentObject(VenueStore())
}
