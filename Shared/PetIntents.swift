import ActivityKit
import AppIntents

// LiveActivityIntents are performed in the app's process (launched in the
// background if needed), so they share the app's storage. None of them open
// the app, touch the network, or read anything outside IslandPet's own data.

// MARK: - Care

struct FeedPetIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Feed Pet"
    static var description = IntentDescription("Give your IslandPet a snack.")

    init() {}

    func perform() async throws -> some IntentResult {
        await PetEngine.apply(event: .fed) { pet, now in pet.fed(at: now) }
        return .result()
    }
}

struct PlayPetIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Play with Pet"
    static var description = IntentDescription("Play with your IslandPet.")

    init() {}

    func perform() async throws -> some IntentResult {
        await PetEngine.apply(event: .played) { pet, now in pet.played(at: now) }
        return .result()
    }
}

/// Lets you re-summon from Shortcuts / Siri / the Action button, or from a
/// Shortcuts automation (e.g. every morning) to dodge the 8-hour limit.
struct SummonPetIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Summon Pet"
    static var description = IntentDescription("Put your IslandPet back in the Dynamic Island.")

    init() {}

    func perform() async throws -> some IntentResult {
        try await PetEngine.summon()
        return .result()
    }
}

// MARK: - Tricks ("Hey Siri, tell IslandPet to roll over")

struct DoTrickIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Do a Trick"
    static var description = IntentDescription("Ask your IslandPet to do a trick in the Dynamic Island.")

    @Parameter(title: "Trick")
    var trick: PetTrick

    init() {}
    init(trick: PetTrick) { self.trick = trick }

    static var parameterSummary: some ParameterSummary {
        Summary("Ask the pet to \(\.$trick)")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let pet = PetEngine.current()
        guard trick.isUnlocked(for: pet, at: .now) else {
            return .result(dialog: "\(pet.name) hasn't learned that one yet. \(trick.lockedHint).")
        }
        let chosen = trick
        await PetEngine.apply(event: .trick, note: chosen.rawValue, spontaneous: false) { pet, now in
            var s = pet.doingTrick(chosen, at: now)
            s.thought = chosen.reaction
            return s
        }
        return .result(dialog: "\(pet.name): \(chosen.reaction)")
    }
}

// MARK: - Daily mood check-in

struct LogMoodIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Log Today's Mood"
    static var description = IntentDescription("Tell your IslandPet how your day was.")

    @Parameter(title: "Mood")
    var mood: DayMood

    init() {}
    init(mood: DayMood) { self.mood = mood }

    func perform() async throws -> some IntentResult {
        let m = mood
        await PetEngine.apply(event: .mood, note: m.rawValue, spontaneous: false) { pet, now in
            var s = pet.loggedMood(m, at: now)
            switch m {
            case .great: s.thought = "Yay! I'm so happy for you!"
            case .okay: s.thought = "Okay days are good days too."
            case .rough: s.thought = "Sorry it was rough. I'm right here. 🐾"
            }
            return s
        }
        return .result()
    }
}

// MARK: - Senses (run these from Shortcuts automations)

struct LeftHomeIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Pet Sense: Left Home"
    static var description = IntentDescription("Use in a 'Leave Home' automation. Your pet waits by the door and counts how long you've been gone.")
    init() {}
    func perform() async throws -> some IntentResult {
        await PetEngine.sense(.leftHome) { pet, now in pet.leftHome(at: now) }
        return .result()
    }
}

struct ArrivedHomeIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Pet Sense: Arrived Home"
    static var description = IntentDescription("Use in an 'Arrive Home' automation. Your pet greets you at the door.")
    init() {}
    func perform() async throws -> some IntentResult {
        await PetEngine.sense(.arrivedHome) { pet, now in pet.arrivedHome(at: now) }
        return .result()
    }
}

struct WokeUpIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Pet Sense: Woke Up"
    static var description = IntentDescription("Use in an 'Alarm is stopped' automation. Your pet wakes up with you and keeps a morning streak.")
    init() {}
    func perform() async throws -> some IntentResult {
        await PetEngine.sense(.wokeUp) { pet, now in pet.wokeUp(at: now) }
        return .result()
    }
}

struct ChargerConnectedIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Pet Sense: Charger Connected"
    static var description = IntentDescription("Use in a 'Charger is connected' automation. Your pet curls up for a nap.")
    init() {}
    func perform() async throws -> some IntentResult {
        await PetEngine.sense(.chargerOn) { pet, now in pet.charger(connected: true, at: now) }
        return .result()
    }
}

struct ChargerDisconnectedIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Pet Sense: Charger Disconnected"
    static var description = IntentDescription("Use in a 'Charger is disconnected' automation. Your pet wakes from its nap.")
    init() {}
    func perform() async throws -> some IntentResult {
        await PetEngine.sense(.chargerOff) { pet, now in pet.charger(connected: false, at: now) }
        return .result()
    }
}

struct BatteryLowIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Pet Sense: Battery Low"
    static var description = IntentDescription("Use in a 'Battery level falls below 20%' automation. Your pet panics until you charge.")
    init() {}
    func perform() async throws -> some IntentResult {
        await PetEngine.sense(.batteryLow) { pet, now in pet.batteryLow(at: now) }
        return .result()
    }
}
