import ActivityKit
import Foundation

struct PetAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var pet: PetState
    }
    /// When this Live Activity was started (they last at most 8 hours).
    var summonedAt: Date
}

// MARK: - Event log (powers the diary, sleep guess, streaks, mood calendar)

enum PetEventKind: String, Codable, Hashable {
    case fed, played, leftHome, arrivedHome, wokeUp, chargerOn, chargerOff, batteryLow, trick, mood
    case musicOn, musicOff, sleepTimer, song
}

struct PetEvent: Codable, Hashable, Identifiable {
    var id = UUID()
    var kind: PetEventKind
    var at: Date
    var note: String?
}

// MARK: - Private on-device storage

/// All data lives in the app's own sandbox, in files protected by iOS Data
/// Protection (encrypted until you first unlock the phone after a restart).
/// Nothing is ever sent anywhere: the app contains no networking code, and
/// the CI build fails if any is added.
enum PetStore {
    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("IslandPet", isDirectory: true)
    }

    static func read<T: Decodable>(_ type: T.Type, _ file: String) -> T? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(file)) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func write<T: Encodable>(_ value: T, _ file: String) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(value)
            try data.write(to: folder.appendingPathComponent(file),
                           options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            // Storage failure is non-fatal: the Live Activity keeps a copy.
        }
    }

    static func eraseAll() {
        try? FileManager.default.removeItem(at: folder)
        UserDefaults.standard.removeObject(forKey: "islandpet.state.v1")
    }
}

/// The event history, kept in memory after the first read so each update
/// doesn't re-read and re-parse the whole file (saves battery).
enum EventLog {
    private static let file = "events.json"
    private static let maxEvents = 1500
    private static let lock = NSLock()
    private static var cache: [PetEvent]?

    static func all() -> [PetEvent] {
        lock.lock(); defer { lock.unlock() }
        if let cache { return cache }
        let loaded = PetStore.read([PetEvent].self, file) ?? []
        cache = loaded
        return loaded
    }

    static func append(_ event: PetEvent) {
        var events = all()
        events.append(event)
        if events.count > maxEvents { events.removeFirst(events.count - maxEvents) }
        lock.lock(); cache = events; lock.unlock()
        PetStore.write(events, file)
    }

    static func last(_ kind: PetEventKind) -> PetEvent? {
        all().last { $0.kind == kind }
    }

    static func resetCache() {
        lock.lock(); cache = nil; lock.unlock()
    }
}

// MARK: - Engine

/// Loads/saves the pet and pushes changes to the running Live Activity.
///
/// No App Group is used (free Apple IDs can't reliably get one). Instead the
/// Live Activity's own content state is treated as a second source of truth:
/// `LiveActivityIntent`s run in the app's process, so they can read it,
/// change it and write it back to the app's own storage.
enum PetEngine {
    static let maxLifetime: TimeInterval = 8 * 3600
    private static let stateFile = "pet.json"
    private static let legacyKey = "islandpet.state.v1"

    static func loadStored() -> PetState? {
        if let pet = PetStore.read(PetState.self, stateFile) { return pet }
        // Migrate from version 1, which used UserDefaults.
        if let data = UserDefaults.standard.data(forKey: legacyKey),
           let pet = try? JSONDecoder().decode(PetState.self, from: data) {
            save(pet)
            UserDefaults.standard.removeObject(forKey: legacyKey)
            return pet
        }
        return nil
    }

    static func save(_ pet: PetState) {
        PetStore.write(pet, stateFile)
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

    /// Set by the app: current battery level (0...1) and whether it's charging.
    static var batteryProvider: (@MainActor () -> (level: Float, charging: Bool)?)?

    /// Automatic senses (no automation needed): every time the dog wakes up
    /// for any reason it glances at the battery, and infers charger naps,
    /// low-battery panic and a morning wake-up (first unplug after 4 AM).
    /// Automations, if you add them, just make these instant.
    static func withBattery(_ pet: PetState, at now: Date) async -> PetState {
        guard let provider = batteryProvider,
              let battery = await MainActor.run(body: { provider() }) else { return pet }
        var s = pet
        let cal = Calendar.current
        if battery.charging != s.charging {
            EventLog.append(PetEvent(kind: battery.charging ? .chargerOn : .chargerOff, at: now, note: "auto"))
            s = s.charger(connected: battery.charging, at: now)
            let hour = cal.component(.hour, from: now)
            let wokeToday = EventLog.all().contains { $0.kind == .wokeUp && cal.isDate($0.at, inSameDayAs: now) }
            if !battery.charging, (4..<12).contains(hour), !wokeToday {
                EventLog.append(PetEvent(kind: .wokeUp, at: now, note: "auto"))
                s = s.wokeUp(at: now)
            }
        }
        let recentlyPanicked = (EventLog.last(.batteryLow)?.at ?? .distantPast) > now.addingTimeInterval(-3 * 3600)
        if !battery.charging, battery.level >= 0, battery.level < 0.2, !recentlyPanicked {
            EventLog.append(PetEvent(kind: .batteryLow, at: now, note: "auto"))
            s = s.batteryLow(at: now)
        }
        return s
    }

    /// Home sense used by both the geofence and the automations; whichever
    /// comes first wins, the other is ignored.
    static func senseHome(arriving: Bool) async {
        let pet = current()
        if arriving, pet.awaySince == nil { return }
        if !arriving, pet.awaySince != nil { return }
        await apply(event: arriving ? .arrivedHome : .leftHome) { pet, now in
            arriving ? pet.arrivedHome(at: now) : pet.leftHome(at: now)
        }
    }

    /// Set by the app: plays the Lost & found bark.
    static var barkHandler: (@MainActor () async -> Void)?

    /// Set by the app (only it may read Apple Music). Returns what's playing,
    /// or nil if nothing is or you haven't allowed it.
    static var nowPlayingProvider: (@MainActor () -> NowPlaying?)?

    /// Refreshes the song from Apple Music, logging each new song once.
    static func withNowPlaying(_ pet: PetState) async -> PetState {
        guard let provider = nowPlayingProvider else { return pet }
        let np = await MainActor.run { provider() }
        var s = pet
        if let np, np.isPlaying, np.title != pet.nowPlaying?.title {
            EventLog.append(PetEvent(kind: .song, at: Date(), note: "\(np.title) — \(np.artist)"))
        }
        s.nowPlaying = np
        return s
    }

    /// Applies a change, logs it, lets the dog think, then saves and updates
    /// the Dynamic Island.
    @discardableResult
    static func apply(event: PetEventKind? = nil, note: String? = nil, spontaneous: Bool = true,
                      _ change: (PetState, Date) -> PetState) async -> PetState {
        let now = Date()
        if let event { EventLog.append(PetEvent(kind: event, at: now, note: note)) }
        var pet = await withNowPlaying(change(current(), now))
        pet = await withBattery(pet, at: now)
        pet = PetBrain.mull(pet, at: now, allowSpontaneous: spontaneous)
        save(pet)
        await push(pet)
        await PetNotifier.sync(pet)
        return pet
    }

    /// For senses: ignores repeats of the same event within a minute, so a
    /// misfiring automation can't spam the dog.
    static func sense(_ kind: PetEventKind, _ change: (PetState, Date) -> PetState) async {
        if let last = EventLog.last(kind), Date().timeIntervalSince(last.at) < 60 { return }
        await apply(event: kind, change)
    }

    static func content(for pet: PetState) -> ActivityContent<PetAttributes.ContentState> {
        ActivityContent(state: .init(pet: pet), staleDate: pet.nextMoodChange(after: .now))
    }

    /// Updates the island only when something you could see actually changed.
    /// Hunger drifting on its own doesn't count (the island computes it from
    /// the time), so routine wake-ups cost no redraw.
    static func push(_ pet: PetState) async {
        let now = Date()
        for activity in activities {
            if looksSame(activity.content.state.pet, pet, at: now),
               activity.content.staleDate == pet.nextMoodChange(after: now) {
                continue
            }
            await activity.update(content(for: pet))
        }
    }

    private static func looksSame(_ a: PetState, _ b: PetState, at now: Date) -> Bool {
        func normalized(_ p: PetState) -> PetState {
            var s = p.settled(at: now)
            s.hunger = s.hunger.rounded()
            s.happiness = s.happiness.rounded()
            return s
        }
        return normalized(a) == normalized(b)
    }

    /// Re-renders the activity with the current time (used by background refresh).
    static func refresh() async {
        await apply { pet, now in pet.settled(at: now) }
    }

    static var activitiesEnabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    /// Ends any old activity and starts a fresh 8-hour one.
    @discardableResult
    static func summon() async throws -> Activity<PetAttributes> {
        var pet = await withNowPlaying(current().settled(at: .now))
        pet = PetBrain.mull(pet, at: .now, allowSpontaneous: false)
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

    /// Deletes every bit of data and starts over with a new puppy.
    static func eraseAll() async {
        for activity in activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        PetStore.eraseAll()
        EventLog.resetCache()
        await PetNotifier.cancelAll()
        save(.newborn())
    }
}

// MARK: - Battery saver

/// Battery saver: on when you turn it on in Settings, or automatically while
/// iPhone Low Power Mode is on. It pauses Live song sync, Apple Intelligence
/// thoughts and the app's idle animation, and asks iOS for fewer background
/// refreshes. Senses, care buttons and the island keep working.
enum PowerSaver {
    static let key = "batterySaver"
    static var userOn: Bool { UserDefaults.standard.bool(forKey: key) }
    static var lowPowerMode: Bool { ProcessInfo.processInfo.isLowPowerModeEnabled }
    static var on: Bool { userOn || lowPowerMode }
}
