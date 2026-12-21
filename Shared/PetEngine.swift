import ActivityKit
import Foundation

struct PetAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var pet: PetState
    }
    /// When this Live Activity was started (they last at most 8 hours).
    var summonedAt: Date
}

/// Loads/saves the pet and pushes changes to the running Live Activity.
///
/// No App Group is used (free Apple IDs can't reliably get one). Instead the
/// Live Activity's own content state is treated as a second source of truth:
/// `LiveActivityIntent`s run in the app's process, so they can read it,
/// change it and write it back to the app's own UserDefaults.
enum PetEngine {
    static let maxLifetime: TimeInterval = 8 * 3600
    private static let storeKey = "islandpet.state.v1"

    static func loadStored() -> PetState? {
        guard let data = UserDefaults.standard.data(forKey: storeKey) else { return nil }
        return try? JSONDecoder().decode(PetState.self, from: data)
    }

    static func save(_ pet: PetState) {
        if let data = try? JSONEncoder().encode(pet) {
            UserDefaults.standard.set(data, forKey: storeKey)
        }
    }

    static var activities: [Activity<PetAttributes>] { Activity<PetAttributes>.activities }

    static var liveActivity: Activity<PetAttributes>? {
        activities.first { $0.activityState == .active || $0.activityState == .stale }
    }

    /// The freshest copy of the pet, wherever it lives.
    static func current() -> PetState {
        let stored = loadStored()
        let live = liveActivity?.content.state.pet
        switch (stored, live) {
        case let (s?, l?): return l.updatedAt > s.updatedAt ? l : s
        case let (s?, nil): return s
        case let (nil, l?): return l
        default:
            let pet = PetState.newborn()
            save(pet)
            return pet
        }
    }

    @discardableResult
    static func apply(_ change: (PetState, Date) -> PetState) async -> PetState {
        let now = Date()
        let pet = change(current(), now)
        save(pet)
        await push(pet)
        return pet
    }

    static func content(for pet: PetState) -> ActivityContent<PetAttributes.ContentState> {
        ActivityContent(state: .init(pet: pet), staleDate: pet.nextMoodChange(after: .now))
    }

    static func push(_ pet: PetState) async {
        for activity in activities {
            await activity.update(content(for: pet))
        }
    }

    /// Re-renders the activity with the current time (used by background refresh).
    static func refresh() async {
        let pet = current().settled(at: .now)
        save(pet)
        await push(pet)
    }

    static var activitiesEnabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    /// Ends any old activity and starts a fresh 8-hour one.
    @discardableResult
    static func summon() async throws -> Activity<PetAttributes> {
        let pet = current().settled(at: .now)
        save(pet)
        for activity in activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        return try Activity.request(
            attributes: PetAttributes(summonedAt: .now),
            content: content(for: pet),
            pushType: nil   // no push = no paid developer account needed
        )
    }

    static func dismiss() async {
        let pet = current()
        for activity in activities {
            await activity.end(content(for: pet), dismissalPolicy: .immediate)
        }
    }
}
