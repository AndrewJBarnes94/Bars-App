//
//  Venue.swift
//  FellasBarApp
//

import Foundation
import CoreLocation
import MapKit

enum DayOfWeek: String, CaseIterable, Identifiable, Codable {
    case sunday = "Sunday"
    case monday = "Monday"
    case tuesday = "Tuesday"
    case wednesday = "Wednesday"
    case thursday = "Thursday"
    case friday = "Friday"
    case saturday = "Saturday"

    var id: String { rawValue }

    var short: String {
        String(rawValue.prefix(3))
    }

    static var today: DayOfWeek {
        let index = Calendar.current.component(.weekday, from: Date()) - 1
        return DayOfWeek.allCases[index]
    }
}

enum VenueType: String, CaseIterable, Codable {
    case bar = "Bar"
    case brewery = "Brewery"
    case restaurant = "Restaurant"
    case pub = "Pub"
    case winery = "Winery"
    case sportsBar = "Sports Bar"
    case dogBar = "Dog Bar"

    var icon: String {
        switch self {
        case .bar: return "wineglass"
        case .brewery: return "mug"
        case .restaurant: return "fork.knife"
        case .pub: return "house"
        case .winery: return "wineglass.fill"
        case .sportsBar: return "sportscourt"
        case .dogBar: return "pawprint.fill"
        }
    }

    var searchQuery: String {
        switch self {
        case .bar: return "bar"
        case .brewery: return "brewery"
        case .restaurant: return "restaurant bar"
        case .pub: return "pub"
        case .winery: return "winery"
        case .sportsBar: return "sports bar"
        case .dogBar: return "dog friendly bar"
        }
    }
}

// MARK: - Time Parser

private struct TimeParser {
    /// Parses strings like "4:00 PM", "4 PM", "4pm" into (hour24, minute).
    /// Returns nil if unparseable.
    static func parse(_ timeString: String) -> (hour: Int, minute: Int)? {
        let s = timeString.trimmingCharacters(in: .whitespaces).lowercased()
        let isPM = s.hasSuffix("pm")
        let isAM = s.hasSuffix("am")
        guard isPM || isAM else { return nil }

        let timePart = s
            .replacingOccurrences(of: "pm", with: "")
            .replacingOccurrences(of: "am", with: "")
            .trimmingCharacters(in: .whitespaces)

        let components = timePart.split(separator: ":").map { String($0) }
        guard let hourStr = components.first, let hour = Int(hourStr) else { return nil }
        let minute = components.count > 1 ? (Int(components[1]) ?? 0) : 0

        var hour24 = hour % 12
        if isPM { hour24 += 12 }
        return (hour24, minute)
    }

    /// Returns true if the current clock time falls within [start, end].
    /// Handles midnight-crossing ranges (e.g. "10:00 PM" – "2:00 AM").
    static func isNow(start: String, end: String) -> Bool {
        guard let s = parse(start), let e = parse(end) else { return false }

        let now = Calendar.current.dateComponents([.hour, .minute], from: Date())
        guard let nowHour = now.hour, let nowMinute = now.minute else { return false }

        let startMins = s.hour * 60 + s.minute
        let endMins   = e.hour * 60 + e.minute
        let nowMins   = nowHour * 60 + nowMinute

        if startMins <= endMins {
            // Normal range (e.g. 16:00 – 19:00)
            return nowMins >= startMins && nowMins <= endMins
        } else {
            // Midnight-crossing range (e.g. 22:00 – 02:00)
            return nowMins >= startMins || nowMins <= endMins
        }
    }
}

struct Special: Identifiable, Codable {
    let id: UUID
    var serverId: Int64?
    let name: String
    let description: String
    let originalPrice: Double?
    let specialPrice: Double
    let dayOfWeek: String // "Monday", "Tuesday", etc. or "Daily"
    let startTime: String?   // e.g. "4:00 PM"
    let endTime: String?     // e.g. "7:00 PM"

    var savings: Double? {
        guard let original = originalPrice else { return nil }
        return original - specialPrice
    }

    var timeRangeDisplay: String? {
        guard let s = startTime, let e = endTime else { return nil }
        return "\(s) – \(e)"
    }

    var isHappeningNow: Bool {
        let isToday = dayOfWeek == DayOfWeek.today.rawValue || dayOfWeek == "Daily"
        guard isToday else { return false }
        // No time window = all day
        guard let start = startTime, let end = endTime else { return true }
        return TimeParser.isNow(start: start, end: end)
    }

    init(
        name: String,
        description: String,
        originalPrice: Double?,
        specialPrice: Double,
        dayOfWeek: String,
        startTime: String? = nil,
        endTime: String? = nil
    ) {
        self.id = UUID()
        self.serverId = nil
        self.name = name
        self.description = description
        self.originalPrice = originalPrice
        self.specialPrice = specialPrice
        self.dayOfWeek = dayOfWeek
        self.startTime = startTime
        self.endTime = endTime
    }

    enum CodingKeys: String, CodingKey {
        case serverId = "id"
        case name, description, originalPrice, specialPrice, dayOfWeek
        case startTime, endTime
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = UUID()
        self.serverId = try container.decodeIfPresent(Int64.self, forKey: .serverId)
        self.name = try container.decode(String.self, forKey: .name)
        self.description = try container.decode(String.self, forKey: .description)
        self.originalPrice = try container.decodeIfPresent(Double.self, forKey: .originalPrice)
        self.specialPrice = try container.decode(Double.self, forKey: .specialPrice)
        self.dayOfWeek = try container.decode(String.self, forKey: .dayOfWeek)
        self.startTime = try container.decodeIfPresent(String.self, forKey: .startTime)
        self.endTime = try container.decodeIfPresent(String.self, forKey: .endTime)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(serverId, forKey: .serverId)
        try container.encode(name, forKey: .name)
        try container.encode(description, forKey: .description)
        try container.encodeIfPresent(originalPrice, forKey: .originalPrice)
        try container.encode(specialPrice, forKey: .specialPrice)
        try container.encode(dayOfWeek, forKey: .dayOfWeek)
        try container.encodeIfPresent(startTime, forKey: .startTime)
        try container.encodeIfPresent(endTime, forKey: .endTime)
    }
}

struct Venue: Identifiable, Codable {
    let id: UUID
    var serverId: Int64?
    let name: String
    let type: VenueType
    var imageURL: String?
    var rating: Double?
    var reviewCount: Int?
    var distance: Double // in miles
    let address: String
    let coordinate: CLLocationCoordinate2D
    var phone: String?
    var website: String?
    var venueDescription: String?
    var hours: [String: String]? // e.g. ["Monday": "11am - 12am"]
    var isOpen: Bool?
    var specials: [Special]

    init(
        name: String, type: VenueType, imageURL: String? = nil, rating: Double? = nil,
        reviewCount: Int? = nil, distance: Double = 0, address: String,
        coordinate: CLLocationCoordinate2D, phone: String? = nil, website: String? = nil,
        venueDescription: String? = nil, hours: [String: String]? = nil, isOpen: Bool? = nil,
        specials: [Special] = [], serverId: Int64? = nil
    ) {
        self.id = UUID()
        self.serverId = serverId
        self.name = name
        self.type = type
        self.imageURL = imageURL
        self.rating = rating
        self.reviewCount = reviewCount
        self.distance = distance
        self.address = address
        self.coordinate = coordinate
        self.phone = phone
        self.website = website
        self.venueDescription = venueDescription
        self.hours = hours
        self.isOpen = isOpen
        self.specials = specials
    }

    func specials(for day: DayOfWeek) -> [Special] {
        specials.filter { $0.dayOfWeek == day.rawValue || $0.dayOfWeek == "Daily" }
    }

    var todaysSpecials: [Special] {
        specials(for: .today)
    }

    var happeningNowSpecials: [Special] {
        specials.filter { $0.isHappeningNow }
    }

    var hasActiveSpecials: Bool {
        !happeningNowSpecials.isEmpty
    }

    var isCurrentlyOpen: Bool {
        if let open = isOpen { return open }
        guard let hours = hours,
              let todayHours = hours[DayOfWeek.today.rawValue],
              !todayHours.isEmpty,
              todayHours.lowercased() != "closed" else { return false }
        let parts = todayHours.components(separatedBy: " - ")
        guard parts.count == 2 else { return false }
        return TimeParser.isNow(
            start: parts[0].trimmingCharacters(in: .whitespaces),
            end: parts[1].trimmingCharacters(in: .whitespaces)
        )
    }

    // MARK: - Codable

    enum CodingKeys: String, CodingKey {
        case serverId = "id"
        case name, type, address, phone, website, specials
        case imageURL = "imageUrl"
        case rating, reviewCount
        case venueDescription = "description"
        case isOpen, latitude, longitude, hours
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = UUID()
        self.serverId = try container.decodeIfPresent(Int64.self, forKey: .serverId)
        self.name = try container.decode(String.self, forKey: .name)

        let typeString = try container.decode(String.self, forKey: .type)
        self.type = VenueType(rawValue: typeString) ?? .bar

        self.imageURL = try container.decodeIfPresent(String.self, forKey: .imageURL)
        self.rating = try container.decodeIfPresent(Double.self, forKey: .rating)
        self.reviewCount = try container.decodeIfPresent(Int.self, forKey: .reviewCount)
        self.address = try container.decodeIfPresent(String.self, forKey: .address) ?? ""
        self.phone = try container.decodeIfPresent(String.self, forKey: .phone)
        self.website = try container.decodeIfPresent(String.self, forKey: .website)
        self.venueDescription = try container.decodeIfPresent(String.self, forKey: .venueDescription)
        self.isOpen = try container.decodeIfPresent(Bool.self, forKey: .isOpen)
        self.hours = try container.decodeIfPresent([String: String].self, forKey: .hours)
        self.specials = try container.decodeIfPresent([Special].self, forKey: .specials) ?? []

        let lat = try container.decodeIfPresent(Double.self, forKey: .latitude) ?? 0
        let lng = try container.decodeIfPresent(Double.self, forKey: .longitude) ?? 0
        self.coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lng)

        self.distance = 0
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(serverId, forKey: .serverId)
        try container.encode(name, forKey: .name)
        try container.encode(type.rawValue, forKey: .type)
        try container.encodeIfPresent(imageURL, forKey: .imageURL)
        try container.encodeIfPresent(rating, forKey: .rating)
        try container.encodeIfPresent(reviewCount, forKey: .reviewCount)
        try container.encode(address, forKey: .address)
        try container.encodeIfPresent(phone, forKey: .phone)
        try container.encodeIfPresent(website, forKey: .website)
        try container.encodeIfPresent(venueDescription, forKey: .venueDescription)
        try container.encodeIfPresent(isOpen, forKey: .isOpen)
        try container.encodeIfPresent(hours, forKey: .hours)
        try container.encode(specials, forKey: .specials)
        try container.encode(coordinate.latitude, forKey: .latitude)
        try container.encode(coordinate.longitude, forKey: .longitude)
    }

    // MARK: - MapKit conversion

    static func from(mapItem: MKMapItem, type: VenueType, distanceMiles: Double) -> Venue {
        let name = mapItem.name ?? "Unknown Venue"
        let address = [
            mapItem.placemark.subThoroughfare,
            mapItem.placemark.thoroughfare,
            mapItem.placemark.locality
        ].compactMap { $0 }.joined(separator: " ")

        return Venue(
            name: name,
            type: type,
            distance: distanceMiles,
            address: address.isEmpty ? "Address unavailable" : address,
            coordinate: mapItem.placemark.coordinate,
            phone: mapItem.phoneNumber,
            website: mapItem.url?.absoluteString
        )
    }
}

// MARK: - Sample Data
extension Venue {
    static let sampleVenues: [Venue] = [
        Venue(
            name: "The Rusty Tap",
            type: .bar,
            imageURL: "rusty_tap",
            rating: 4.5,
            reviewCount: 234,
            distance: 0.3,
            address: "123 Main St",
            coordinate: CLLocationCoordinate2D(latitude: 40.7580, longitude: -73.9855),
            phone: "(555) 123-4567",
            website: "https://therustytap.com",
            venueDescription: "A cozy neighborhood bar with craft cocktails, cold beers on tap, and a laid-back atmosphere perfect for unwinding after work.",
            hours: [
                "Monday": "4pm - 12am", "Tuesday": "4pm - 12am",
                "Wednesday": "4pm - 2am", "Thursday": "4pm - 2am",
                "Friday": "2pm - 2am", "Saturday": "12pm - 2am", "Sunday": "12pm - 10pm"
            ],
            isOpen: true,
            specials: [
                Special(name: "Happy Hour", description: "$3 domestic drafts", originalPrice: 6.0, specialPrice: 3.0, dayOfWeek: "Daily", startTime: "4:00 PM", endTime: "7:00 PM"),
                Special(name: "Wing Wednesday", description: "50¢ wings with drink purchase", originalPrice: nil, specialPrice: 0.50, dayOfWeek: "Wednesday", startTime: "5:00 PM", endTime: "9:00 PM"),
                Special(name: "Taco Tuesday", description: "$2 street tacos", originalPrice: 5.0, specialPrice: 2.0, dayOfWeek: "Tuesday", startTime: "6:00 PM", endTime: "10:00 PM")
            ]
        ),
        Venue(
            name: "Hopworks Brewery",
            type: .brewery,
            imageURL: "hopworks",
            rating: 4.8,
            reviewCount: 512,
            distance: 0.8,
            address: "456 Craft Ave",
            coordinate: CLLocationCoordinate2D(latitude: 40.7614, longitude: -73.9776),
            phone: "(555) 234-5678",
            website: "https://hopworksbrewery.com",
            venueDescription: "Award-winning craft brewery featuring rotating seasonal taps, a full kitchen, and weekend live music on the patio.",
            hours: [
                "Monday": "Closed", "Tuesday": "3pm - 10pm",
                "Wednesday": "3pm - 10pm", "Thursday": "3pm - 11pm",
                "Friday": "12pm - 12am", "Saturday": "11am - 12am", "Sunday": "11am - 9pm"
            ],
            isOpen: true,
            specials: [
                Special(name: "Tasting Flight", description: "4 beers for $12", originalPrice: 20.0, specialPrice: 12.0, dayOfWeek: "Daily", startTime: "3:00 PM", endTime: "6:00 PM"),
                Special(name: "Pint Night", description: "$4 pints all night", originalPrice: 7.0, specialPrice: 4.0, dayOfWeek: "Thursday", startTime: "5:00 PM", endTime: "8:00 PM"),
                Special(name: "Brunch & Brews", description: "Brunch entree + 2 beers $18", originalPrice: 28.0, specialPrice: 18.0, dayOfWeek: "Sunday", startTime: "11:00 AM", endTime: "3:00 PM")
            ]
        ),
        Venue(
            name: "Downtown Grill & Bar",
            type: .restaurant,
            imageURL: "downtown_grill",
            rating: 4.2,
            reviewCount: 189,
            distance: 1.2,
            address: "789 Center Blvd",
            coordinate: CLLocationCoordinate2D(latitude: 40.7549, longitude: -73.9840),
            phone: "(555) 345-6789",
            website: "https://downtowngrillbar.com",
            venueDescription: "Upscale casual dining with an extensive cocktail list, premium steaks, and a rooftop patio overlooking downtown.",
            hours: [
                "Monday": "11am - 10pm", "Tuesday": "11am - 10pm",
                "Wednesday": "11am - 10pm", "Thursday": "11am - 11pm",
                "Friday": "11am - 12am", "Saturday": "10am - 12am", "Sunday": "10am - 9pm"
            ],
            isOpen: true,
            specials: [
                Special(name: "2-for-1 Apps", description: "All appetizers BOGO", originalPrice: nil, specialPrice: 0.0, dayOfWeek: "Monday", startTime: "3:00 PM", endTime: "6:00 PM"),
                Special(name: "Date Night", description: "2 entrees + bottle of wine $60", originalPrice: 90.0, specialPrice: 60.0, dayOfWeek: "Friday", startTime: "6:00 PM", endTime: "10:00 PM"),
                Special(name: "Burger & Beer", description: "Any burger + draft $14", originalPrice: 22.0, specialPrice: 14.0, dayOfWeek: "Wednesday", startTime: "4:00 PM", endTime: "8:00 PM")
            ]
        ),
        Venue(
            name: "O'Malley's Pub",
            type: .pub,
            imageURL: "omalleys",
            rating: 4.4,
            reviewCount: 321,
            distance: 0.5,
            address: "321 Irish Way",
            coordinate: CLLocationCoordinate2D(latitude: 40.7605, longitude: -73.9933),
            phone: "(555) 456-7890",
            website: "https://omalleyspub.com",
            venueDescription: "Authentic Irish pub with live folk music, hearty traditional fare, and the best Guinness pour in town.",
            hours: [
                "Monday": "3pm - 12am", "Tuesday": "3pm - 2am",
                "Wednesday": "3pm - 12am", "Thursday": "3pm - 12am",
                "Friday": "12pm - 2am", "Saturday": "12pm - 2am", "Sunday": "12pm - 11pm"
            ],
            isOpen: false,
            specials: [
                Special(name: "Trivia Tuesday", description: "Free entry, win bar tabs", originalPrice: nil, specialPrice: 0.0, dayOfWeek: "Tuesday", startTime: "7:00 PM", endTime: "10:00 PM"),
                Special(name: "Fish & Chips Friday", description: "$12 fish & chips + pint", originalPrice: 22.0, specialPrice: 12.0, dayOfWeek: "Friday", startTime: "4:00 PM", endTime: "8:00 PM"),
                Special(name: "Sunday Roast", description: "Traditional roast dinner $15", originalPrice: 24.0, specialPrice: 15.0, dayOfWeek: "Sunday", startTime: "12:00 PM", endTime: "5:00 PM")
            ]
        ),
        Venue(
            name: "Valley View Winery",
            type: .winery,
            imageURL: "valley_view",
            rating: 4.9,
            reviewCount: 156,
            distance: 3.2,
            address: "1000 Vineyard Rd",
            coordinate: CLLocationCoordinate2D(latitude: 40.7484, longitude: -73.9967),
            phone: "(555) 567-8901",
            website: "https://valleyviewwinery.com",
            venueDescription: "Boutique winery with panoramic valley views, artisan cheese boards, and award-winning small-batch wines.",
            hours: [
                "Monday": "Closed", "Tuesday": "Closed",
                "Wednesday": "12pm - 8pm", "Thursday": "12pm - 8pm",
                "Friday": "12pm - 10pm", "Saturday": "11am - 10pm", "Sunday": "11am - 6pm"
            ],
            isOpen: true,
            specials: [
                Special(name: "Wine Down Sunday", description: "Half-price bottles", originalPrice: nil, specialPrice: 0.0, dayOfWeek: "Sunday", startTime: "3:00 PM", endTime: "6:00 PM"),
                Special(name: "Tasting Special", description: "5 wines + cheese board $25", originalPrice: 40.0, specialPrice: 25.0, dayOfWeek: "Saturday", startTime: "11:00 AM", endTime: "4:00 PM"),
                Special(name: "Rosé Thursday", description: "All rosé by the glass $6", originalPrice: 12.0, specialPrice: 6.0, dayOfWeek: "Thursday", startTime: "5:00 PM", endTime: "8:00 PM")
            ]
        ),
        Venue(
            name: "The End Zone",
            type: .sportsBar,
            imageURL: "end_zone",
            rating: 4.1,
            reviewCount: 445,
            distance: 1.5,
            address: "555 Stadium Dr",
            coordinate: CLLocationCoordinate2D(latitude: 40.7527, longitude: -73.9772),
            phone: "(555) 678-9012",
            website: "https://theendzone.com",
            venueDescription: "The ultimate sports bar with 30 big screens, loaded nachos, buckets of beer, and every game you could want.",
            hours: [
                "Monday": "11am - 1am", "Tuesday": "11am - 12am",
                "Wednesday": "11am - 12am", "Thursday": "11am - 1am",
                "Friday": "11am - 2am", "Saturday": "10am - 2am", "Sunday": "10am - 1am"
            ],
            isOpen: true,
            specials: [
                Special(name: "Game Day Buckets", description: "5 beers for $15", originalPrice: 30.0, specialPrice: 15.0, dayOfWeek: "Sunday", startTime: "12:00 PM", endTime: "8:00 PM"),
                Special(name: "Monday Night Special", description: "$2 tacos + $4 margaritas", originalPrice: nil, specialPrice: 2.0, dayOfWeek: "Monday", startTime: "6:00 PM", endTime: "11:00 PM"),
                Special(name: "Wing & Pint Combo", description: "10 wings + pint $12", originalPrice: 20.0, specialPrice: 12.0, dayOfWeek: "Thursday", startTime: "5:00 PM", endTime: "9:00 PM")
            ]
        ),
        Venue(
            name: "Craft & Cork",
            type: .bar,
            imageURL: "craft_cork",
            rating: 4.6,
            reviewCount: 278,
            distance: 0.9,
            address: "88 Vine St",
            coordinate: CLLocationCoordinate2D(latitude: 40.7590, longitude: -73.9800),
            phone: "(555) 789-0123",
            website: "https://craftandcork.com",
            venueDescription: "Modern cocktail bar specializing in craft spirits, natural wines, and inventive small plates in a sleek setting.",
            hours: [
                "Monday": "Closed", "Tuesday": "5pm - 12am",
                "Wednesday": "5pm - 12am", "Thursday": "5pm - 1am",
                "Friday": "4pm - 2am", "Saturday": "4pm - 2am", "Sunday": "4pm - 11pm"
            ],
            isOpen: true,
            specials: [
                Special(name: "Industry Night", description: "50% off for service workers", originalPrice: nil, specialPrice: 0.0, dayOfWeek: "Tuesday", startTime: "5:00 PM", endTime: "9:00 PM"),
                Special(name: "Cocktail Class", description: "Learn + drink for $20", originalPrice: 40.0, specialPrice: 20.0, dayOfWeek: "Wednesday", startTime: "6:00 PM", endTime: "8:00 PM"),
                Special(name: "Natural Wine Friday", description: "All natural wines $8/glass", originalPrice: 14.0, specialPrice: 8.0, dayOfWeek: "Friday", startTime: "4:00 PM", endTime: "7:00 PM")
            ]
        ),
        Venue(
            name: "Ironside Brewing Co.",
            type: .brewery,
            imageURL: "ironside",
            rating: 4.7,
            reviewCount: 389,
            distance: 2.1,
            address: "202 Industrial Pkwy",
            coordinate: CLLocationCoordinate2D(latitude: 40.7450, longitude: -73.9900),
            phone: "(555) 890-1234",
            website: "https://ironsidebrewing.com",
            venueDescription: "Industrial-chic taproom with 20 house-brewed beers, food trucks on weekends, and a dog-friendly patio.",
            hours: [
                "Monday": "Closed", "Tuesday": "Closed",
                "Wednesday": "3pm - 10pm", "Thursday": "3pm - 10pm",
                "Friday": "12pm - 11pm", "Saturday": "11am - 11pm", "Sunday": "11am - 8pm"
            ],
            isOpen: true,
            specials: [
                Special(name: "Growler Fill", description: "Any growler fill $10", originalPrice: 18.0, specialPrice: 10.0, dayOfWeek: "Wednesday", startTime: "3:00 PM", endTime: "7:00 PM"),
                Special(name: "Hoppy Hour", description: "$5 all IPAs", originalPrice: 8.0, specialPrice: 5.0, dayOfWeek: "Thursday", startTime: "3:00 PM", endTime: "6:00 PM"),
                Special(name: "Brewer's Brunch", description: "Brunch plate + flight $22", originalPrice: 34.0, specialPrice: 22.0, dayOfWeek: "Saturday", startTime: "11:00 AM", endTime: "2:00 PM")
            ]
        )
    ]
}
