import Foundation
import Observation

@Observable
final class FavoritesStore {
    private let key = "starredEventIDs"
    private let defaults: UserDefaults

    private(set) var ids: Set<String>

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.ids = Set(defaults.stringArray(forKey: key) ?? [])
    }

    func contains(_ event: FairEvent) -> Bool {
        ids.contains(event.id)
    }

    func toggle(_ event: FairEvent) {
        if ids.contains(event.id) {
            ids.remove(event.id)
        } else {
            ids.insert(event.id)
        }
        defaults.set(Array(ids), forKey: key)
    }

    var isEmpty: Bool { ids.isEmpty }
}
