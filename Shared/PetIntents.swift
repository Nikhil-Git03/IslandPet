import ActivityKit
import AppIntents

// LiveActivityIntents are performed in the app's process (launched in the
// background if needed), so they share the app's storage.

struct FeedPetIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Feed Pet"
    static var description = IntentDescription("Give your IslandPet a snack.")

    init() {}

    func perform() async throws -> some IntentResult {
        await PetEngine.apply { pet, now in pet.fed(at: now) }
        return .result()
    }
}

struct PlayPetIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Play with Pet"
    static var description = IntentDescription("Play with your IslandPet.")

    init() {}

    func perform() async throws -> some IntentResult {
        await PetEngine.apply { pet, now in pet.played(at: now) }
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
