import Foundation

// MARK: - Top level

/// Everything the app knows about one year of the fair.
/// Decoded once at launch from `fair2026.json` in the app bundle.
struct FairBook: Codable {
    let fairName: String
    let year: Int
    let timeZoneIdentifier: String
    let location: FairLocation
    let events: [FairEvent]
    let venues: [Venue]
    let notes: [InfoNote]

    var timeZone: TimeZone {
        TimeZone(identifier: timeZoneIdentifier) ?? .current
    }

    /// A calendar pinned to the fair's own time zone, so "today at the fair"
    /// is correct even if the phone is roaming in another zone.
    var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal
    }

    var sortedEvents: [FairEvent] {
        events.sorted { $0.start < $1.start }
    }

    var firstDay: Date? { sortedEvents.first?.start }
    var lastDay: Date? { sortedEvents.map(\.effectiveEnd).max() }

    func venue(named name: String) -> Venue? {
        venues.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }
}

struct FairLocation: Codable {
    let name: String
    let latitude: Double
    let longitude: Double
    let address: String?
}

// MARK: - Events

struct FairEvent: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let start: Date
    /// Nil for events with no published end time (most exhibits and drop-ins).
    let end: Date?
    let venue: String
    let category: EventCategory
    /// What the act actually does — "Hypnotist", "Impressionist". Optional
    /// because the fair book only names the act for some performers; absent
    /// means the book didn't say, not that the performer does nothing.
    let performerRole: String?
    let details: String?
    /// Grandstand and other paid events carry their price rows here.
    let tickets: [TicketPrice]?
    let ticketURL: URL?

    /// Events without a published end are treated as one hour long for
    /// "happening now" purposes. Long-running exhibits should set an explicit end.
    var effectiveEnd: Date {
        end ?? start.addingTimeInterval(60 * 60)
    }

    var isTicketed: Bool {
        !(tickets ?? []).isEmpty
    }

    func isHappening(at date: Date) -> Bool {
        date >= start && date < effectiveEnd
    }

    func startsSoon(after date: Date, within interval: TimeInterval) -> Bool {
        start > date && start <= date.addingTimeInterval(interval)
    }
}

enum EventCategory: String, Codable, CaseIterable, Hashable {
    case rodeo
    case grandstand
    case livestock
    case exhibit
    case music
    case food
    case kids
    case contest
    case general

    var label: String {
        switch self {
        case .rodeo: return "Rodeo"
        case .grandstand: return "Grandstand"
        case .livestock: return "Livestock"
        case .exhibit: return "Exhibits"
        case .music: return "Music"
        case .food: return "Food"
        case .kids: return "Kids"
        case .contest: return "Contests"
        case .general: return "General"
        }
    }

    /// SF Symbol. Kept deliberately literal — a fairgoer glancing at a list
    /// should read the icon before the words.
    var symbol: String {
        switch self {
        case .rodeo: return "figure.equestrian.sports"
        case .grandstand: return "flag.checkered"
        case .livestock: return "hare"
        case .exhibit: return "rosette"
        case .music: return "music.note"
        case .food: return "fork.knife"
        case .kids: return "balloon.2"
        case .contest: return "trophy"
        case .general: return "calendar"
        }
    }
}

// MARK: - Tickets

struct TicketPrice: Codable, Hashable, Identifiable {
    /// e.g. "Adult", "Child 6–12", "Season pass", "Under 5"
    let label: String
    /// Nil means free — render as "Free" rather than "$0".
    let price: Double?
    let note: String?

    var id: String { label }

    var display: String {
        guard let price else { return "Free" }
        if price == price.rounded() {
            return "$\(Int(price))"
        }
        return String(format: "$%.2f", price)
    }
}

// MARK: - Venues and notes

struct Venue: Codable, Hashable, Identifiable {
    let name: String
    let description: String?
    let latitude: Double?
    let longitude: Double?

    var id: String { name }
}

/// Free-form reference material from the back of the book: parking, gate
/// hours, camping, contacts. Rendered as a simple disclosure list.
struct InfoNote: Codable, Hashable, Identifiable {
    let title: String
    let body: String

    var id: String { title }
}

// MARK: - Day grouping

struct FairDay: Identifiable, Hashable {
    let date: Date
    let events: [FairEvent]

    var id: Date { date }
}

extension FairBook {
    /// Groups events into calendar days in the fair's own time zone.
    var days: [FairDay] {
        let cal = calendar
        let grouped = Dictionary(grouping: sortedEvents) { event in
            cal.startOfDay(for: event.start)
        }
        return grouped
            .map { FairDay(date: $0.key, events: $0.value.sorted { $0.start < $1.start }) }
            .sorted { $0.date < $1.date }
    }
}
