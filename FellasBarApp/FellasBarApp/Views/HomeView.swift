//
//  HomeView.swift
//  FellasBarApp
//

import SwiftUI
import MapKit

// MARK: - Filter State

enum SortOption: String, CaseIterable {
    case distance = "Distance"
    case specials = "Most Specials"
}

struct FilterState: Equatable {
    var radiusMiles: Double = 3.0
    var showOpenOnly: Bool = false
    var sortBy: SortOption = .distance
}

// MARK: - Home View

struct HomeView: View {
    @EnvironmentObject var store: VenueStore
    @EnvironmentObject var locationManager: LocationManager
    @State private var searchText = ""
    @State private var selectedCategory: VenueType? = nil
    @State private var selectedDay: DayOfWeek = .today
    @State private var showMap = false
    @State private var filterHappeningNow = false
    @State private var filterState = FilterState()
    @State private var showFilters = false
    @AppStorage("searchRadiusMiles") private var appliedRadiusMiles: Double = 3.0
    @State private var showLocationSearch = false
    @State private var customCoordinate: CLLocationCoordinate2D?
    @State private var customLocationName: String?
    @State private var collapsibleVisible = true
    @State private var scrollOffsetHolder = ScrollOffsetHolder()

    private var activeCoordinate: CLLocationCoordinate2D? {
        customCoordinate ?? locationManager.userLocation?.coordinate
    }

    private var displayLocationName: String {
        customLocationName ?? locationManager.locationName
    }

    // Shown above the map / loading / error states (not needed in list state — lives in ScrollView)
    @ViewBuilder private var filtersHeader: some View {
        CategoryFilterView(selectedCategory: $selectedCategory)
            .padding(.bottom, 12)
        DayPickerView(selectedDay: $selectedDay, filterHappeningNow: $filterHappeningNow)
            .padding(.bottom, 16)
    }

    private var hasActiveFilters: Bool {
        filterState.showOpenOnly ||
        filterState.sortBy != .distance ||
        filterState.radiusMiles != 3.0
    }

    private var filteredVenues: [Venue] {
        var result = store.filteredVenues(search: searchText, category: selectedCategory, day: selectedDay)

        // Enforce radius strictly — MapKit results are not bounded precisely by the search region
        result = result.filter { $0.distance <= filterState.radiusMiles }

        if filterHappeningNow {
            result = result.filter { $0.hasActiveSpecials }
        }
        if filterState.showOpenOnly {
            result = result.filter { $0.isCurrentlyOpen }
        }
        switch filterState.sortBy {
        case .distance:
            result.sort { $0.distance < $1.distance }
        case .specials:
            result.sort { $0.specials(for: selectedDay).count > $1.specials(for: selectedDay).count }
        }
        return result
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Always visible — zIndex keeps these above the sliding collapsible
                LocationHeader(
                    displayName: displayLocationName,
                    isCustom: customCoordinate != nil,
                    onTap: { showLocationSearch = true }
                )
                .zIndex(1)

                SearchBar(text: $searchText)
                    .padding(.horizontal)
                    .padding(.bottom, 12)
                    .zIndex(1)

                // Content
                if locationManager.authorizationStatus == .denied || locationManager.authorizationStatus == .restricted {
                    filtersHeader
                    VStack(spacing: 16) {
                        Image(systemName: "location.slash")
                            .font(.system(size: 50))
                            .foregroundColor(.orange)
                        Text("Location Access Needed")
                            .font(.title3)
                            .fontWeight(.bold)
                        Text("Enable location access to discover nearby venues and specials.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 40)
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            Text("Open Settings")
                                .fontWeight(.semibold)
                                .padding(.horizontal, 24)
                                .padding(.vertical, 10)
                                .background(Color.orange)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                        }
                    }
                    .frame(maxHeight: .infinity)
                    .padding(.top, 40)
                } else if store.isLoading && store.venues.isEmpty {
                    filtersHeader
                    VStack(spacing: 12) {
                        ProgressView()
                            .scaleEffect(1.2)
                        Text("Finding nearby venues...")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxHeight: .infinity)
                    .padding(.top, 60)
                } else if showMap {
                    filtersHeader
                    VenueMapView(
                        venues: filteredVenues,
                        selectedDay: selectedDay,
                        userLocation: activeCoordinate,
                        radiusMiles: appliedRadiusMiles
                    )
                    .transition(.opacity)
                } else {
                    // Collapsible section — .move(edge: .top) slides it upward while the VStack
                    // collapses the space simultaneously. zIndex(1) on LocationHeader/SearchBar
                    // ensures the content disappears behind them as it exits, not over them.
                    VStack(spacing: 0) {
                        if collapsibleVisible {
                            VStack(spacing: 0) {
                                CategoryFilterView(selectedCategory: $selectedCategory)
                                    .padding(.bottom, 12)

                                DayPickerView(selectedDay: $selectedDay, filterHappeningNow: $filterHappeningNow)
                                    .padding(.bottom, 16)

                                NavigationLink(destination: HappeningNowView()) {
                                    PromoBanner()
                                }
                                .buttonStyle(.plain)
                                .padding(.horizontal)
                                .padding(.bottom, 16)

                                HStack {
                                    Text("Nearby Venues")
                                        .font(.title2)
                                        .fontWeight(.bold)
                                    Spacer()
                                    HStack(spacing: 8) {
                                        Button { showFilters = true } label: {
                                            ZStack(alignment: .topTrailing) {
                                                Image(systemName: "slider.horizontal.3")
                                                    .font(.body)
                                                    .foregroundColor(.orange)
                                                    .padding(8)
                                                    .background(Color(.systemGray6))
                                                    .cornerRadius(8)
                                                if hasActiveFilters {
                                                    Circle()
                                                        .fill(Color.orange)
                                                        .frame(width: 8, height: 8)
                                                        .offset(x: 2, y: -2)
                                                }
                                            }
                                        }
                                        Button {
                                            withAnimation(.easeInOut(duration: 0.3)) { showMap.toggle() }
                                        } label: {
                                            Image(systemName: showMap ? "list.bullet" : "map")
                                                .font(.body)
                                                .foregroundColor(.orange)
                                                .padding(8)
                                                .background(Color(.systemGray6))
                                                .cornerRadius(8)
                                        }
                                    }
                                }
                                .padding(.horizontal)
                                .padding(.bottom, 12)

                                HStack {
                                    Image(systemName: "scope")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                    Text("Within \(appliedRadiusMiles < 1 ? String(format: "%.1f", appliedRadiusMiles) : String(format: "%.0f", appliedRadiusMiles)) mi · \(filteredVenues.count) venue\(filteredVenues.count == 1 ? "" : "s")")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Spacer()
                                }
                                .padding(.horizontal)
                                .padding(.bottom, 8)
                            }
                            .transition(.move(edge: .top))
                        }
                    }
                    .clipped()

                    ScrollView {
                        VStack(spacing: 0) {
                            // 1pt scroll-position anchor — its minY in the named coordinate space
                            // equals the negative scroll offset with no re-render side-effects.
                            GeometryReader { geo in
                                Color.clear.preference(
                                    key: ScrollOffsetPreferenceKey.self,
                                    value: geo.frame(in: .named("venueList")).minY
                                )
                            }
                            .frame(height: 1)

                            LazyVStack(spacing: 16) {
                                ForEach(filteredVenues) { venue in
                                    NavigationLink(destination: VenueDetailView(venue: venue)) {
                                        VenueCard(venue: venue, selectedDay: selectedDay)
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.horizontal)
                                }

                                if filteredVenues.isEmpty {
                                    VStack(spacing: 12) {
                                        Image(systemName: "magnifyingglass")
                                            .font(.system(size: 40))
                                            .foregroundColor(.gray)
                                        Text("No venues found")
                                            .font(.headline)
                                            .foregroundColor(.secondary)
                                        Text("Try adjusting your filters or search")
                                            .font(.subheadline)
                                            .foregroundColor(.gray)
                                    }
                                    .padding(.top, 40)
                                }
                            }
                            .padding(.top, 15)
                            .padding(.bottom, 20)
                        }
                    }
                    .coordinateSpace(name: "venueList")
                    .scrollDismissesKeyboard(.immediately)
                    .refreshable {
                        guard let coord = activeCoordinate else { return }
                        await store.fetchDBVenues(force: true)
                        await store.fetchNearbyVenues(
                            near: coord,
                            locationManager: locationManager,
                            radiusMiles: appliedRadiusMiles,
                            force: true
                        )
                    }
                    .onPreferenceChange(ScrollOffsetPreferenceKey.self) { offset in
                        let delta = offset - scrollOffsetHolder.lastOffset
                        scrollOffsetHolder.lastOffset = offset
                        // Scroll up (positive delta) → reveal immediately; scroll down past threshold → hide
                        if delta > 4 && !collapsibleVisible {
                            withAnimation(.easeOut(duration: 0.18)) { collapsibleVisible = true }
                        } else if delta < -4 && offset < -30 && collapsibleVisible {
                            withAnimation(.easeIn(duration: 0.22)) { collapsibleVisible = false }
                        }
                    }
                }
            }
            .background(Color(.systemGroupedBackground))
            .simultaneousGesture(TapGesture().onEnded {
                UIApplication.shared.sendAction(
                    #selector(UIResponder.resignFirstResponder),
                    to: nil, from: nil, for: nil
                )
            })
            .onAppear {
                filterState.radiusMiles = appliedRadiusMiles
            }
            .sheet(isPresented: $showFilters, onDismiss: {
                // Only re-fetch when radius is expanded — shrinking is handled by the distance filter
                if filterState.radiusMiles > appliedRadiusMiles,
                   let coord = customCoordinate ?? locationManager.userLocation?.coordinate {
                    appliedRadiusMiles = filterState.radiusMiles
                    Task {
                        await store.fetchNearbyVenues(
                            near: coord,
                            locationManager: locationManager,
                            radiusMiles: filterState.radiusMiles,
                            force: true
                        )
                    }
                } else {
                    appliedRadiusMiles = filterState.radiusMiles
                }
            }) {
                FilterSheet(filterState: $filterState)
            }
            .sheet(isPresented: $showLocationSearch) {
                LocationSearchView(
                    onSelectLocation: { coord, name in
                        customCoordinate = coord
                        customLocationName = name
                        Task {
                            await store.fetchNearbyVenues(
                                near: coord,
                                locationManager: locationManager,
                                radiusMiles: appliedRadiusMiles,
                                force: true
                            )
                        }
                    },
                    onUseCurrentLocation: {
                        customCoordinate = nil
                        customLocationName = nil
                        if let loc = locationManager.userLocation {
                            Task {
                                await store.fetchNearbyVenues(
                                    near: loc.coordinate,
                                    locationManager: locationManager,
                                    radiusMiles: appliedRadiusMiles,
                                    force: true
                                )
                            }
                        }
                    }
                )
            }
        }
    }
}

// MARK: - Filter Sheet

struct FilterSheet: View {
    @Binding var filterState: FilterState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                // Radius
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Search Radius")
                            Spacer()
                            Text(filterState.radiusMiles < 1
                                 ? String(format: "%.1f mi", filterState.radiusMiles)
                                 : String(format: "%.0f mi", filterState.radiusMiles))
                                .foregroundColor(.orange)
                                .fontWeight(.semibold)
                        }
                        Slider(value: $filterState.radiusMiles, in: 0.5...50, step: 0.5)
                            .tint(.orange)
                        HStack {
                            Text("0.5 mi")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("50 mi")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                // Availability
                Section("Availability") {
                    Toggle("Open Now Only", isOn: $filterState.showOpenOnly)
                        .tint(.orange)
                }

                // Sort By
                Section("Sort By") {
                    Picker("Sort By", selection: $filterState.sortBy) {
                        ForEach(SortOption.allCases, id: \.self) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.vertical, 4)
                }

                // Reset
                Section {
                    Button(role: .destructive) {
                        filterState = FilterState()
                    } label: {
                        HStack {
                            Spacer()
                            Text("Reset Filters")
                            Spacer()
                        }
                    }
                }
            }
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundColor(.orange)
                }
            }
        }
    }
}

// MARK: - Location Header
struct LocationHeader: View {
    @EnvironmentObject var locationManager: LocationManager
    var displayName: String? = nil
    var isCustom: Bool = false
    var onTap: () -> Void = {}

    var body: some View {
        HStack {
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(isCustom ? "Custom Location" : "Now")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    HStack(spacing: 4) {
                        Image(systemName: isCustom ? "mappin" : "location.fill")
                            .font(.caption)
                            .foregroundColor(.orange)
                        Text(displayName ?? locationManager.locationName)
                            .font(.headline)
                            .foregroundColor(.primary)
                        Image(systemName: "chevron.down")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Button(action: {}) {
                Image(systemName: "bell")
                    .font(.title3)
                    .foregroundColor(.primary)
            }
        }
        .padding()
    }
}

// MARK: - Search Bar
struct SearchBar: View {
    @Binding var text: String

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.gray)
            TextField("Search bars, breweries, specials...", text: $text)
                .textFieldStyle(.plain)
            if !text.isEmpty {
                Button(action: { text = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.gray)
                }
            }
        }
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
}

// MARK: - Category Filter
struct CategoryFilterView: View {
    @Binding var selectedCategory: VenueType?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                CategoryPill(
                    title: "All",
                    icon: "square.grid.2x2",
                    isSelected: selectedCategory == nil
                ) {
                    selectedCategory = nil
                }

                ForEach(VenueType.allCases, id: \.self) { type in
                    CategoryPill(
                        title: type.rawValue,
                        icon: type.icon,
                        isSelected: selectedCategory == type
                    ) {
                        selectedCategory = type
                    }
                }
            }
            .padding(.horizontal)
        }
    }
}

struct CategoryPill: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption)
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(isSelected ? Color.orange : Color(.systemBackground))
            .foregroundColor(isSelected ? .white : .primary)
            .cornerRadius(20)
            .shadow(color: .black.opacity(0.05), radius: 3, x: 0, y: 1)
        }
    }
}

// MARK: - Day Picker
struct DayPickerView: View {
    @Binding var selectedDay: DayOfWeek
    @Binding var filterHappeningNow: Bool

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // "Now" pill
                Button {
                    filterHappeningNow = true
                } label: {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(filterHappeningNow ? Color.white : Color.red)
                            .frame(width: 7, height: 7)
                        Text("Now")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(filterHappeningNow ? Color.orange : Color(.systemBackground))
                    .foregroundColor(filterHappeningNow ? .white : .primary)
                    .cornerRadius(10)
                    .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
                }

                ForEach(DayOfWeek.allCases) { day in
                    let isToday = day == .today
                    let isSelected = selectedDay == day && !filterHappeningNow

                    Button {
                        selectedDay = day
                        filterHappeningNow = false
                    } label: {
                        VStack(spacing: 4) {
                            Text(day.short)
                                .font(.caption)
                                .fontWeight(.medium)
                            if isToday {
                                Circle()
                                    .fill(isSelected ? Color.white : Color.orange)
                                    .frame(width: 5, height: 5)
                            }
                        }
                        .frame(width: 44, height: 44)
                        .background(isSelected ? Color.orange : Color(.systemBackground))
                        .foregroundColor(isSelected ? .white : .primary)
                        .cornerRadius(10)
                        .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
                    }
                }
            }
            .padding(.horizontal)
        }
    }
}

// MARK: - Promo Banner
struct PromoBanner: View {
    var body: some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 16)
                .fill(
                    LinearGradient(
                        colors: [Color.orange, Color.red.opacity(0.8)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Happy Hour Finder")
                        .font(.headline)
                        .foregroundColor(.white)
                    Text("Find the best deals happening right now")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.9))
                }

                Spacer()

                Image(systemName: "clock.badge.checkmark")
                    .font(.system(size: 40))
                    .foregroundColor(.white.opacity(0.3))
            }
            .padding()
        }
        .frame(height: 80)
    }
}

// MARK: - Shimmer
struct ShimmerView: View {
    @State private var phase: CGFloat = 0

    var body: some View {
        Rectangle()
            .fill(Color(.systemGray5))
            .overlay(
                GeometryReader { geo in
                    Rectangle()
                        .fill(LinearGradient(
                            colors: [.clear, Color.white.opacity(0.6), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(width: geo.size.width * 0.5)
                        .offset(x: phase * (geo.size.width + geo.size.width * 0.5) - geo.size.width * 0.5)
                }
                .clipped()
            )
            .onAppear {
                withAnimation(.linear(duration: 1.0).repeatForever(autoreverses: false)) {
                    phase = 1
                }
            }
    }
}

// MARK: - Venue Card
struct VenueCard: View {
    let venue: Venue
    var selectedDay: DayOfWeek = .today
    @EnvironmentObject var store: VenueStore

    private var daySpecials: [Special] {
        venue.specials(for: selectedDay)
    }

    private var cardImagePlaceholder: some View {
        Rectangle()
            .fill(LinearGradient(
                colors: [Color.gray.opacity(0.3), Color.gray.opacity(0.1)],
                startPoint: .top, endPoint: .bottom
            ))
            .overlay(
                Image(systemName: venue.type.icon)
                    .font(.system(size: 50))
                    .foregroundColor(.gray.opacity(0.5))
            )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Image
            ZStack(alignment: .topTrailing) {
                if let urlString = venue.imageURL, let url = URL(string: urlString) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFill()
                        case .empty:
                            ShimmerView()
                        default:
                            cardImagePlaceholder
                        }
                    }
                } else {
                    cardImagePlaceholder
                }

                HStack(spacing: 6) {
                    Button {
                        store.toggleFavorite(venue)
                    } label: {
                        Image(systemName: store.isFavorite(venue) ? "heart.fill" : "heart")
                            .font(.body)
                            .foregroundColor(store.isFavorite(venue) ? .red : .white)
                            .padding(8)
                            .background(.ultraThinMaterial)
                            .cornerRadius(8)
                    }

                    if let isOpen = venue.isOpen {
                        Text(isOpen ? "Open" : "Closed")
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(isOpen ? Color.green : Color.red)
                            .foregroundColor(.white)
                            .cornerRadius(4)
                    }
                }
                .padding(8)
            }
            .frame(maxWidth: .infinity, minHeight: 140, maxHeight: 140)
            .clipped()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(venue.name)
                        .font(.headline)
                        .lineLimit(1)

                    Spacer()

                    if let rating = venue.rating {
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
                }

                HStack {
                    Text(venue.type.rawValue)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("•")
                        .foregroundColor(.secondary)
                    Text(String(format: "%.1f mi", venue.distance))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if !daySpecials.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Text("\(selectedDay == .today ? "Today's" : "\(selectedDay.rawValue)") Specials")
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundColor(.orange)

                            if selectedDay == .today && venue.hasActiveSpecials {
                                HStack(spacing: 3) {
                                    Circle()
                                        .fill(Color.green)
                                        .frame(width: 6, height: 6)
                                    Text("Live")
                                        .font(.caption2)
                                        .fontWeight(.bold)
                                        .foregroundColor(.green)
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.green.opacity(0.12))
                                .cornerRadius(4)
                            }
                        }

                        ForEach(daySpecials.prefix(2)) { special in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Image(systemName: "tag.fill")
                                        .font(.caption2)
                                        .foregroundColor(.green)
                                    Text(special.name)
                                        .font(.caption)
                                        .fontWeight(.medium)
                                    Text("- \(special.description)")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                if let timeRange = special.timeRangeDisplay {
                                    Text(timeRange)
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                        .padding(.leading, 16)
                                }
                            }
                        }
                    }
                    .padding(.top, 4)
                }
            }
            .padding(12)
        }
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 2)
    }
}

// MARK: - Location Search

private class LocationCompleter: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    @Published var suggestions: [MKLocalSearchCompletion] = []
    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
    }

    func update(query: String) {
        completer.queryFragment = query
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        DispatchQueue.main.async { [weak self] in
            self?.suggestions = completer.results
        }
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        suggestions = []
    }
}

struct LocationSearchView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var completer = LocationCompleter()
    @State private var searchText = ""
    @FocusState private var isFocused: Bool

    let onSelectLocation: (CLLocationCoordinate2D, String) -> Void
    let onUseCurrentLocation: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.gray)
                    TextField("City, address, or ZIP code", text: $searchText)
                        .focused($isFocused)
                        .autocorrectionDisabled()
                        .onChange(of: searchText) { _, newValue in
                            completer.update(query: newValue)
                        }
                    if !searchText.isEmpty {
                        Button { searchText = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.gray)
                        }
                    }
                }
                .padding(12)
                .background(Color(.systemGray6))
                .cornerRadius(12)
                .padding()

                List {
                    Button {
                        onUseCurrentLocation()
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "location.fill")
                                .font(.body)
                                .foregroundColor(.white)
                                .frame(width: 32, height: 32)
                                .background(Color.orange)
                                .cornerRadius(8)
                            Text("Use Current Location")
                                .foregroundColor(.primary)
                                .fontWeight(.medium)
                        }
                    }

                    if !completer.suggestions.isEmpty {
                        Section("Suggestions") {
                            ForEach(completer.suggestions, id: \.self) { suggestion in
                                Button {
                                    resolve(suggestion)
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: "mappin.circle.fill")
                                            .font(.body)
                                            .foregroundColor(.white)
                                            .frame(width: 32, height: 32)
                                            .background(Color(.systemGray4))
                                            .cornerRadius(8)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(suggestion.title)
                                                .foregroundColor(.primary)
                                                .font(.subheadline)
                                            if !suggestion.subtitle.isEmpty {
                                                Text(suggestion.subtitle)
                                                    .foregroundColor(.secondary)
                                                    .font(.caption)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
            .navigationTitle("Change Location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear { isFocused = true }
        }
    }

    private func resolve(_ suggestion: MKLocalSearchCompletion) {
        let request = MKLocalSearch.Request(completion: suggestion)
        Task {
            if let response = try? await MKLocalSearch(request: request).start(),
               let item = response.mapItems.first {
                let coord = item.placemark.coordinate
                let name = suggestion.title
                await MainActor.run {
                    onSelectLocation(coord, name)
                    dismiss()
                }
            }
        }
    }
}


// MARK: - Scroll Tracking Helpers

/// Reference-type holder so updating lastOffset doesn't trigger SwiftUI re-renders.
private final class ScrollOffsetHolder {
    var lastOffset: CGFloat = 0
}

private struct ScrollOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

#Preview {
    HomeView()
        .environmentObject(VenueStore())
        .environmentObject(LocationManager())
}
