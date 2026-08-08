import Foundation
import Observation
import UserNotifications

/// Local notifications for starred events, five minutes before the gate.
///
/// Everything is keyed on the event id, so a star and its reminder can never
/// drift apart. There is no server involved — these are `UNCalendarNotification`
/// requests handed to iOS, which delivers them whether or not the app is running.
@Observable
final class EventReminders {

    /// How far ahead of the start time the reminder fires.
    static let leadTime: TimeInterval = 5 * 60

    enum Permission: Equatable {
        case unknown
        case granted
        case denied
    }

    private(set) var permission: Permission = .unknown

    private let center = UNUserNotificationCenter.current()
    private let presenter = ForegroundPresenter()

    init() {
        // Without a delegate iOS silently swallows notifications while the app
        // is open — which at a fairground is most of the time.
        center.delegate = presenter
    }

    private static func identifier(for eventID: String) -> String { "event-\(eventID)" }

    // MARK: - Permission

    @discardableResult
    func refreshPermission() async -> Permission {
        let settings = await center.notificationSettings()
        let resolved: Permission
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: resolved = .granted
        case .denied: resolved = .denied
        default: resolved = .unknown
        }
        permission = resolved
        return resolved
    }

    /// Asks only when there's a reason to — the first time an event is starred,
    /// not on a cold launch before the user has shown any interest.
    @discardableResult
    func requestAuthorizationIfNeeded() async -> Bool {
        if await refreshPermission() == .granted { return true }
        guard permission == .unknown else { return false }
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        permission = granted ? .granted : .denied
        return granted
    }

    // MARK: - Scheduling

    /// Called after a star is toggled. Starring an event that already started
    /// schedules nothing, which is why this can't just mirror the star set.
    func update(for event: FairEvent, starred: Bool, timeZone: TimeZone) async {
        guard starred else {
            cancel(eventID: event.id)
            return
        }
        guard await requestAuthorizationIfNeeded() else { return }
        await schedule(event, timeZone: timeZone)
    }

    private func schedule(_ event: FairEvent, timeZone: TimeZone) async {
        let fireDate = event.start.addingTimeInterval(-Self.leadTime)
        guard fireDate > .now else { return }   // Nothing useful to say about the past.

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute],
                                                 from: fireDate)

        let content = UNMutableNotificationContent()
        content.title = event.title
        content.body = "Starts in 5 minutes at \(event.venue)."
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: Self.identifier(for: event.id),
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        )
        try? await center.add(request)
    }

    func cancel(eventID: String) {
        center.removePendingNotificationRequests(
            withIdentifiers: [Self.identifier(for: eventID)]
        )
    }

    /// Rebuilds every pending reminder from the starred set.
    ///
    /// Run at launch because the two can fall out of step in ways a toggle
    /// never sees: permission granted after the fact, a reinstall, or an event
    /// whose time moved in an updated schedule file. Cancel-then-add is cheap
    /// at this size and is the only version that's genuinely idempotent.
    func sync(starredIDs: Set<String>, book: FairBook) async {
        guard await refreshPermission() == .granted else { return }

        let pending = await center.pendingNotificationRequests()
        let ours = pending.map(\.identifier).filter { $0.hasPrefix("event-") }
        center.removePendingNotificationRequests(withIdentifiers: ours)

        for event in book.events where starredIDs.contains(event.id) {
            await schedule(event, timeZone: book.timeZone)
        }
    }
}

/// Shows the banner even when the app is frontmost.
private final class ForegroundPresenter: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}
