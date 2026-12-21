import Foundation

/// The dog's "mind of its own".
///
/// Safety by design:
/// - It only ever *chooses* from a fixed set of wants (`PetWant`) and tricks it
///   already knows. It cannot take any other action, open apps, read data or
///   talk to the internet.
/// - Its inputs are only the pet's own state and the senses you set up.
/// - Everything runs on the phone. The optional Apple Intelligence voice
///   (PetVoice, app only) can rephrase thoughts, never decide anything.
enum PetBrain {
    /// How long before a cuddly dog starts missing you (1 h … 4 h).
    static func missThreshold(_ pet: PetState) -> TimeInterval {
        (4 - 3 * pet.traits.cuddly) * 3600
    }

    static func decide(_ pet: PetState, at now: Date) -> PetWant {
        if let until = pet.greetUntil, now < until { return .celebrate }
        if pet.festivity(at: now).hat == .party { return .celebrate }
        if pet.hunger(at: now) >= 50 { return .snack }
        if let away = pet.awaySince, now.timeIntervalSince(away) > missThreshold(pet) { return .company }
        if PetState.isNight(now) || pet.charging { return .nap }
        if pet.happiness(at: now) < 45 + pet.traits.energy * 20 { return .play }
        if pet.traits.curious > 0.6, Double.random(in: 0...1) < 0.5 { return .explore }
        return .chill
    }

    private static let lines: [PetWant: [String]] = [
        .snack: [
            "My tummy is doing the rumble thing.",
            "Is it snack o'clock? Feels like snack o'clock.",
            "I can smell food. Somewhere. Probably.",
            "One bone. Just one. Please?",
        ],
        .play: [
            "Throw something. Anything!",
            "I have SO much energy right now.",
            "Play with me? Pleeease?",
            "I'd chase a ball to the moon.",
        ],
        .nap: [
            "Five more minutes… or five hours.",
            "This is a good spot for a nap.",
            "Dreaming about bones.",
            "Shh. Charging my tail.",
        ],
        .company: [
            "The door hasn't opened in ages…",
            "Guarding the house. Come back soon!",
            "Is that you? …No. Still waiting.",
            "I saved your spot on the couch.",
        ],
        .celebrate: [
            "Best. Day. Ever!",
            "My tail can't stop wagging.",
            "Party time! 🎉",
            "Everything is wonderful right now.",
        ],
        .explore: [
            "What's on the other side of the notch?",
            "I sniffed a pixel. It was crunchy.",
            "I think I heard a squirrel.",
            "Is the clock up here a giant treat?",
        ],
        .chill: [
            "Just vibing up here.",
            "Nice view from the island.",
            "Life is good. Mostly naps.",
            "I like it when you check on me.",
        ],
    ]

    static func line(for want: PetWant, pet: PetState, at now: Date) -> String {
        if want == .celebrate, let name = pet.festivity(at: now).name {
            switch name {
            case "Your birthday": return "Happy birthday, human! 🎂"
            case "Adoption day": return "It's our anniversary! 🐾"
            case "New Year": return "Happy New Year! 🎆"
            default: break
            }
        }
        if want == .chill, pet.festivity(at: now).name == "Diwali" { return "Happy Diwali! The diya is so warm. 🪔" }
        if want == .chill, pet.festivity(at: now).hat == .santa, Bool.random() { return "Is Santa bringing bones this year?" }
        if let until = pet.sleepTimerUntil, now < until {
            return ["Soft music… eyes closing…", "Sleepy tunes are the best tunes.", "Goodnight, human. 🌙"].randomElement()!
        }
        if let song = pet.song(at: now), want != .snack {
            switch song.vibe {
            case .headbang: return "\(song.title) makes my ears flap!"
            case .chill: return "\(song.title)… so cozy."
            case .dance: return "I can't stop dancing to \(song.title)!"
            case .rap: return "Yo. \(song.artist) is spitting facts."
            case .vibe: return "♪ \(song.title) is a bop."
            }
        }
        if pet.isListening(at: now), want != .snack {
            return ["This song slaps. 🎧", "My tail is keeping the beat.", "Turn it up! Woof!", "Is this the one about bones?"].randomElement()!
        }
        if want == .celebrate, pet.greet == .morning { return "Good morning! We're up! ☀️" }
        if want == .celebrate, pet.greet == .home { return "You're back! You're BACK!" }
        return lines[want]?.randomElement() ?? "Woof."
    }

    /// Lets the dog update its own wants and thoughts, and sometimes do a
    /// trick all by itself.
    static func mull(_ pet: PetState, at now: Date, allowSpontaneous: Bool) -> PetState {
        var s = pet
        let want = decide(pet, at: now)
        let songChanged = s.song(at: now) != nil && !(s.thought.contains(s.nowPlaying?.title ?? "\u{0}"))
        if want != s.want || s.thought.isEmpty || songChanged || Double.random(in: 0...1) < 0.35 {
            s.want = want
            s.thought = line(for: want, pet: s, at: now)
        }

        let busy = (s.trickUntil ?? .distantPast) > now
        let mood = s.mood(at: now)
        if allowSpontaneous, !busy, mood == .happy || mood == .idle, !s.charging, s.awaySince == nil,
           Double.random(in: 0...1) < 0.05 + 0.07 * s.traits.energy {
            let known = PetTrick.allCases.filter { $0.isUnlocked(for: s, at: now) }
            if let trick = known.randomElement() {
                s.trick = trick
                s.trickUntil = now.addingTimeInterval(45)
                s.thought = "I did a \(trick.title.lowercased()) all by myself!"
            }
        }
        return s
    }
}
