import Foundation
import Observation

@Observable
final class ScheduleStore {

    enum LoadState {
        case loading
        case loaded(FairBook)
        case failed(String)
    }

    private(set) var state: LoadState = .loading

    /// Ticks once a minute so the Now tab stays honest without a manual refresh.
    private(set) var now: Date = .now
    private var timer: Timer?

    var book: FairBook? {
        if case .loaded(let book) = state { return book }
        return nil
    }

    init(resourceName: String = "fair2026") {
        load(resourceName: resourceName)
        startClock()
    }

    deinit {
        timer?.invalidate()
    }

    // MARK: - Loading

    private func load(resourceName: String) {
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "json") else {
            state = .failed("Couldn't find \(resourceName).json in the app bundle. Add it to the target's Copy Bundle Resources phase.")
            return
        }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let book = try decoder.decode(FairBook.self, from: data)
            state = .loaded(book)
        } catch let DecodingError.keyNotFound(key, context) {
            state = .failed("Missing \"\(key.stringValue)\" at \(context.codingPath.map(\.stringValue).joined(separator: " → ")).")
        } catch let DecodingError.dataCorrupted(context) {
            state = .failed("Bad value at \(context.codingPath.map(\.stringValue).joined(separator: " → ")). Dates must look like 2026-08-06T19:00:00-06:00.")
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    // MARK: - Clock

    private func startClock() {
        let timer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in
            self?.now = .now
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Lets you scrub the clock in previews and while testing the Now tab
    /// out of season, without waiting for August.
    func overrideNow(_ date: Date) {
        timer?.invalidate()
        timer = nil
        now = date
    }

    // MARK: - Derived slices

    var happeningNow: [FairEvent] {
        book?.sortedEvents.filter { $0.isHappening(at: now) } ?? []
    }

    /// Anything starting inside the next three hours.
    func startingSoon(within hours: Double = 3) -> [FairEvent] {
        book?.sortedEvents.filter {
            $0.startsSoon(after: now, within: hours * 3600)
        } ?? []
    }

    var restOfToday: [FairEvent] {
        guard let book else { return [] }
        let cal = book.calendar
        let soonCutoff = now.addingTimeInterval(3 * 3600)
        return book.sortedEvents.filter {
            cal.isDate($0.start, inSameDayAs: now) && $0.start > soonCutoff
        }
    }

    var today: FairDay? {
        guard let book else { return nil }
        let cal = book.calendar
        return book.days.first { cal.isDate($0.date, inSameDayAs: now) }
    }

    // MARK: - Fair status

    enum FairStatus {
        case beforeOpening(daysAway: Int, opens: Date)
        case running
        case ended
        case unknown
    }

    var status: FairStatus {
        guard let book, let first = book.firstDay, let last = book.lastDay else {
            return .unknown
        }
        let cal = book.calendar
        if now < first {
            let days = cal.dateComponents([.day], from: cal.startOfDay(for: now),
                                          to: cal.startOfDay(for: first)).day ?? 0
            return .beforeOpening(daysAway: days, opens: first)
        }
        if now > last { return .ended }
        return .running
    }
}
