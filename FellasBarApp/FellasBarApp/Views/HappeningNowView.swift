//
//  HappeningNowView.swift
//  FellasBarApp
//

import SwiftUI

struct HappeningNowView: View {
    @EnvironmentObject var store: VenueStore
    @AppStorage("searchRadiusMiles") private var radiusMiles: Double = 3.0

    private var activeVenues: [Venue] {
        store.venues
            .filter { $0.hasActiveSpecials && $0.distance <= radiusMiles }
            .sorted { $0.distance < $1.distance }
    }

    var body: some View {
        Group {
            if activeVenues.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "clock.badge.xmark")
                        .font(.system(size: 56))
                        .foregroundColor(.gray.opacity(0.4))
                    Text("Nothing Happening Now")
                        .font(.title3)
                        .fontWeight(.bold)
                    Text("No specials are active within \(radiusMiles < 1 ? String(format: "%.1f", radiusMiles) : String(format: "%.0f", radiusMiles)) miles right now. Check back later or expand your radius.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(activeVenues) { venue in
                            NavigationLink(destination: VenueDetailView(venue: venue)
                                .environmentObject(NotificationManager.shared)
                            ) {
                                ActiveVenueRow(venue: venue)
                            }
                            .buttonStyle(.plain)

                            Divider()
                                .padding(.leading, 16)
                        }
                    }
                    .background(Color(.systemBackground))
                    .cornerRadius(16)
                    .padding()
                }
            }
        }
        .navigationTitle("Happening Now")
        .navigationBarTitleDisplayMode(.large)
        .background(Color(.systemGroupedBackground))
    }
}

// MARK: - Active Venue Row

private struct ActiveVenueRow: View {
    let venue: Venue

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Venue info
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(venue.name)
                        .font(.headline)
                        .foregroundColor(.primary)
                    HStack(spacing: 6) {
                        Text(venue.type.rawValue)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        if venue.distance > 0 {
                            Text("·")
                                .foregroundColor(.secondary)
                            Text(String(format: "%.1f mi", venue.distance))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Spacer()

                // Live indicator
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 7, height: 7)
                    Text("Live")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.green)
                }
            }

            // Active specials
            VStack(alignment: .leading, spacing: 6) {
                ForEach(venue.happeningNowSpecials) { special in
                    HStack(spacing: 8) {
                        Image(systemName: "tag.fill")
                            .font(.caption2)
                            .foregroundColor(.orange)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(special.name)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.primary)
                            if let timeRange = special.timeRangeDisplay {
                                Text(timeRange)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }

                        Spacer()

                        if let savings = special.savings {
                            Text("Save $\(String(format: "%.0f", savings))")
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundColor(.green)
                        }
                    }
                }
            }
        }
        .padding()
        .contentShape(Rectangle())
    }
}

#Preview {
    NavigationStack {
        HappeningNowView()
            .environmentObject(VenueStore())
    }
}
