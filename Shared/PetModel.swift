import AppIntents
import Foundation

/// The four base moods.
enum PetMood: String, Codable, Hashable, CaseIterable {
    case idle, sleepy, hungry, happy

    var label: String {
        switch self {
        case .idle: return "Chilling"
        case .sleepy: return "Sleepy"
        case .hungry: return "Hungry!"
        case .happy: return "Happy"
        }
    }
}

/// What the dog currently wants, decided by its own little mind (PetBrain).
enum PetWant: String, Codable, Hashable, CaseIterable {
    case snack, play, nap, company, celebrate, explore, chill

    var label: String {
        switch self {
        case .snack: return "Wants a snack"
        case .play: return "Wants to play"
        case .nap: return "Wants a nap"
        case .company: return "Misses you"
        case .celebrate: return "Feeling festive"
        case .explore: return "Feeling curious"
        case .chill: return "Content"
        }
    }
}

/// Tricks you can ask for with Siri ("Tell IslandPet to roll over").
/// Harder tricks unlock as the dog grows.
enum PetTrick: String, Codable, Hashable, CaseIterable, AppEnum {
    case sit, speak, rollOver, highFive, spin, playDead

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Trick"
    static var caseDisplayRepresentations: [PetTrick: DisplayRepresentation] = [
        .sit: "sit",
        .speak: "speak",
        .rollOver: "roll over",
        .highFive: "high five",
        .spin: "spin",
        .playDead: "play dead",
    ]

    var title: String {
        switch self {
        case .sit: return "Sit"
        case .speak: return "Speak"
        case .rollOver: return "Roll over"
        case .highFive: return "High five"
        case .spin: return "Spin"
        case .playDead: return "Play dead"
        }
    }

    /// Days old and number of times cared for (fed + played) needed.
    var requirement: (days: Int, cares: Int) {
        switch self {
        case .sit, .speak, .rollOver: return (0, 0)
        case .highFive: return (3, 10)
        case .spin: return (7, 25)
        case .playDead: return (14, 50)
        }
    }

    func isUnlocked(for pet: PetState, at date: Date) -> Bool {
        pet.ageDays(at: date) >= requirement.days && pet.timesFed + pet.timesPlayed >= requirement.cares
    }

    var lockedHint: String {
        let r = requirement
        return "Unlocks at day \(r.days) after \(r.cares) feeds/plays"
    }

    var reaction: String {
        switch self {
        case .sit: return "*sits very politely*"
        case .speak: return "WOOF! WOOF!"
        case .rollOver: return "*rolls over, belly up*"
        case .highFive: return "*high five!* 🐾"
        case .spin: return "*spins in a circle*"
        case .playDead: return "*flops over dramatically*"
        }
    }
}

/// Answer to the evening "How was today?" check-in.
enum DayMood: String, Codable, Hashable, CaseIterable, AppEnum {
    case great, okay, rough

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Day mood"
    static var caseDisplayRepresentations: [DayMood: DisplayRepresentation] = [
        .great: "great", .okay: "okay", .rough: "rough",
    ]

    var emoji: String {
        switch self {
        case .great: return "😄"
        case .okay: return "🙂"
        case .rough: return "😣"
        }
    }
}

/// What Apple Music is playing, read on-device with your permission.
struct NowPlaying: Codable, Hashable {
    var title: String
    var artist: String
    var genre: String
    var startedAt: Date          // when this song started (now − position)
    var duration: TimeInterval
    var isPlaying: Bool

    var endsAt: Date { startedAt.addingTimeInterval(max(duration, 1)) }

    func isPlaying(at date: Date) -> Bool {
        isPlaying && (duration <= 0 || date < endsAt)
    }

    var vibe: MusicVibe { MusicVibe(genre: genre) }
}

/// How the dog moves to a genre.
enum MusicVibe {
    case headbang, chill, dance, rap, vibe

    init(genre: String) {
        let g = genre.lowercased()
        func has(_ words: [String]) -> Bool { words.contains { g.contains($0) } }
        if has(["rock", "metal", "punk", "grunge", "alternative", "hardcore"]) { self = .headbang }
        else if has(["classical", "jazz", "ambient", "lo-fi", "lofi", "acoustic", "piano", "chill", "sleep", "soundtrack", "devotional", "ghazal"]) { self = .chill }
        else if has(["hip-hop", "hip hop", "rap", "trap", "desi hip"]) { self = .rap }
        else if has(["pop", "dance", "edm", "electronic", "house", "bollywood", "indian", "k-pop", "latin", "disco", "punjabi"]) { self = .dance }
        else { self = .vibe }
    }

    var label: String {
        switch self {
        case .headbang: return "Headbanging"
        case .chill: return "Chill tunes"
        case .dance: return "Dancing"
        case .rap: return "Nodding along"
        case .vibe: return "Vibing"
        }
    }
}

/// Personality, rolled once at birth. Shapes what the dog wants and says.
struct PetTraits: Codable, Hashable {
    var energy: Double   // wants to play more
    var cuddly: Double   // misses you sooner
    var curious: Double  // daydreams and explores

    static func random() -> PetTraits {
        PetTraits(energy: .random(in: 0.3...0.9),
                  cuddly: .random(in: 0.3...0.9),
                  curious: .random(in: 0.3...0.9))
    }
}

enum GreetKind: String, Codable, Hashable {
    case home, morning
}

/// Everything about the pet. Values like `hunger` are a snapshot taken at
/// `updatedAt`; use the `…(at:)` helpers to get the value at any other time.
/// This lets hunger rise "on its own" without any server or push updates.
struct PetState: Codable, Hashable {
    var name: String
    var hunger: Double        // 0 = full, 100 = starving (at `updatedAt`)
    var happiness: Double     // 0...100 (at `updatedAt`)
    var updatedAt: Date
    var lastCared: Date       // last time it was fed or played with
    var bornAt: Date
    var timesFed: Int
    var timesPlayed: Int

    // Mind
    var traits: PetTraits
    var want: PetWant
    var thought: String

    // Senses (fed by Shortcuts automations)
    var awaySince: Date?
    var charging: Bool
    var panicUntil: Date?
    var greet: GreetKind?
    var greetUntil: Date?

    // Tricks & check-ins
    var trick: PetTrick?
    var trickUntil: Date?
    var lastMoodDay: String?
    var birthday: String?     // "MM-dd", the owner's birthday

    // Music Buddy
    var musicSince: Date?          // music app is open
    var musicGraceUntil: Date?     // keeps headphones on a while after you leave the app
    var sleepTimerUntil: Date?     // bedtime music countdown
    var nowPlaying: NowPlaying?    // Apple Music, if you allowed it

    // Lost & found
    var barkUntil: Date?

    // Tuning
    static let hungerPerHour = 12.0          // ~5.5 h from full to hungry
    static let happinessLossPerHour = 6.0
    static let hungryThreshold = 65.0
    static let sleepyHappiness = 25.0
    static let happyWindow: TimeInterval = 15 * 60
    static let nightStartHour = 23
    static let nightEndHour = 7
    static let moodAskHour = 18

    static func newborn(name: String = "Mochi", at date: Date = .now) -> PetState {
        PetState(name: name, hunger: 20, happiness: 70, updatedAt: date,
                 lastCared: .distantPast, bornAt: date, timesFed: 0, timesPlayed: 0,
                 traits: .random(), want: .chill, thought: "Hi! I live up here now.",
                 awaySince: nil, charging: false, panicUntil: nil, greet: nil, greetUntil: nil,
                 trick: nil, trickUntil: nil, lastMoodDay: nil, birthday: nil,
                 musicSince: nil, musicGraceUntil: nil, sleepTimerUntil: nil, nowPlaying: nil,
                 barkUntil: nil)
    }

    // MARK: Time-based values

    private func hours(until date: Date) -> Double {
        max(0, date.timeIntervalSince(updatedAt)) / 3600
    }

    func hunger(at date: Date) -> Double {
        min(100, hunger + hours(until: date) * Self.hungerPerHour)
    }

    func happiness(at date: Date) -> Double {
        max(0, happiness - hours(until: date) * Self.happinessLossPerHour)
    }

    static func isNight(_ date: Date) -> Bool {
        let hour = Calendar.current.component(.hour, from: date)
        return hour >= nightStartHour || hour < nightEndHour
    }

    func mood(at date: Date) -> PetMood {
        if hunger(at: date) >= Self.hungryThreshold { return .hungry }
        if date.timeIntervalSince(lastCared) < Self.happyWindow { return .happy }
        if Self.isNight(date) || happiness(at: date) < Self.sleepyHappiness { return .sleepy }
        return .idle
    }

    func ageDays(at date: Date) -> Int {
        Calendar.current.dateComponents([.day], from: bornAt, to: date).day ?? 0
    }

    func ageText(at date: Date) -> String {
        let days = ageDays(at: date)
        return days == 1 ? "1 day" : "\(days) days"
    }

    func isAskingMood(at date: Date) -> Bool {
        Calendar.current.component(.hour, from: date) >= Self.moodAskHour
            && lastMoodDay != Self.dayKey(date)
    }

    static func dayKey(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func monthDay(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.month, .day], from: date)
        return String(format: "%02d-%02d", c.month ?? 0, c.day ?? 0)
    }

    // MARK: Changes

    /// Bakes the time-based drift into the stored values.
    func settled(at date: Date) -> PetState {
        var copy = self
        copy.hunger = hunger(at: date)
        copy.happiness = happiness(at: date)
        copy.updatedAt = date
        return copy
    }

    func fed(at date: Date) -> PetState {
        var s = settled(at: date)
        s.hunger = max(0, s.hunger - 40)
        s.happiness = min(100, s.happiness + 8)
        s.lastCared = date
        s.timesFed += 1
        return s
    }

    func played(at date: Date) -> PetState {
        var s = settled(at: date)
        s.happiness = min(100, s.happiness + 25)
        s.hunger = min(100, s.hunger + 6)   // playing burns energy
        s.lastCared = date
        s.timesPlayed += 1
        return s
    }

    func leftHome(at date: Date) -> PetState {
        var s = settled(at: date)
        if s.awaySince == nil { s.awaySince = date }
        s.greet = nil
        return s
    }

    func arrivedHome(at date: Date) -> PetState {
        var s = settled(at: date)
        if s.awaySince != nil {
            s.greet = .home
            s.greetUntil = date.addingTimeInterval(10 * 60)
            s.happiness = min(100, s.happiness + 12)
        }
        s.awaySince = nil
        return s
    }

    func wokeUp(at date: Date) -> PetState {
        var s = settled(at: date)
        s.greet = .morning
        s.greetUntil = date.addingTimeInterval(20 * 60)
        s.happiness = min(100, s.happiness + 5)
        return s
    }

    func charger(connected: Bool, at date: Date) -> PetState {
        var s = settled(at: date)
        s.charging = connected
        if connected { s.panicUntil = nil }
        return s
    }

    func batteryLow(at date: Date) -> PetState {
        var s = settled(at: date)
        if !s.charging { s.panicUntil = date.addingTimeInterval(30 * 60) }
        return s
    }

    func doingTrick(_ trick: PetTrick, at date: Date) -> PetState {
        var s = settled(at: date)
        s.trick = trick
        s.trickUntil = date.addingTimeInterval(60)
        s.happiness = min(100, s.happiness + 5)
        return s
    }

    func musicStarted(at date: Date) -> PetState {
        var s = settled(at: date)
        if s.musicSince == nil { s.musicSince = date }
        s.musicGraceUntil = nil
        s.happiness = min(100, s.happiness + 3)
        return s
    }

    func musicStopped(at date: Date) -> PetState {
        var s = settled(at: date)
        if s.musicSince != nil { s.musicGraceUntil = date.addingTimeInterval(20 * 60) }
        s.musicSince = nil
        return s
    }

    func sleepTimer(minutes: Int, at date: Date) -> PetState {
        var s = settled(at: date)
        s.sleepTimerUntil = date.addingTimeInterval(Double(max(1, min(minutes, 240))) * 60)
        return s
    }

    func isListening(at date: Date) -> Bool {
        if let np = nowPlaying, np.isPlaying(at: date) { return true }
        if nowPlaying?.isPlaying == false, nowPlaying != nil { return false }   // Apple Music says paused
        return musicSince != nil || (musicGraceUntil.map { date < $0 } ?? false)
    }

    /// The song, if Apple Music is playing one right now.
    func song(at date: Date) -> NowPlaying? {
        guard let np = nowPlaying, np.isPlaying(at: date) else { return nil }
        return np
    }

    func loggedMood(_ mood: DayMood, at date: Date) -> PetState {
        var s = settled(at: date)
        s.lastMoodDay = Self.dayKey(date)
        s.happiness = min(100, s.happiness + 5)
        return s
    }

    // MARK: Scheduling helpers

    /// When hunger crosses the "hungry" line, if it hasn't already.
    var hungryAt: Date? {
        guard hunger < Self.hungryThreshold else { return nil }
        let h = (Self.hungryThreshold - hunger) / Self.hungerPerHour
        return updatedAt.addingTimeInterval(h * 3600)
    }

    /// Next moment the displayed pose could change on its own. Used as the
    /// Live Activity's stale date so the system re-renders it then.
    func nextMoodChange(after date: Date) -> Date? {
        var candidates: [Date] = []
        if let hungryAt { candidates.append(hungryAt) }
        candidates.append(lastCared.addingTimeInterval(Self.happyWindow))
        if happiness > Self.sleepyHappiness {
            let h = (happiness - Self.sleepyHappiness) / Self.happinessLossPerHour
            candidates.append(updatedAt.addingTimeInterval(h * 3600))
        }
        let songEnd = (nowPlaying?.isPlaying ?? false) ? nowPlaying?.endsAt : nil
        for d in [trickUntil, greetUntil, panicUntil, musicGraceUntil, sleepTimerUntil, songEnd, barkUntil] {
            if let d { candidates.append(d) }
        }
        let cal = Calendar.current
        for hour in [Self.nightStartHour, Self.nightEndHour, Self.moodAskHour, 0] {   // midnight: new season/festival
            if let d = cal.nextDate(after: date, matching: DateComponents(hour: hour, minute: 0),
                                    matchingPolicy: .nextTime) {
                candidates.append(d)
            }
        }
        return candidates.filter { $0 > date }.min()
    }

    /// Range for `ProgressView(timerInterval:)` so the hunger bar fills up live
    /// inside the Live Activity with no updates at all.
    var hungerTimerRange: ClosedRange<Date> {
        let secondsPerPoint = 3600 / Self.hungerPerHour
        let zero = updatedAt.addingTimeInterval(-hunger * secondsPerPoint)
        return zero...zero.addingTimeInterval(100 * secondsPerPoint)
    }
}

// Decoding tolerates pets saved by older versions (missing fields get defaults),
// so updating the app never resets your dog.
extension PetState {
    enum CodingKeys: String, CodingKey {
        case name, hunger, happiness, updatedAt, lastCared, bornAt, timesFed, timesPlayed
        case traits, want, thought, awaySince, charging, panicUntil, greet, greetUntil
        case trick, trickUntil, lastMoodDay, birthday
        case musicSince, musicGraceUntil, sleepTimerUntil, nowPlaying, barkUntil
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        hunger = try c.decode(Double.self, forKey: .hunger)
        happiness = try c.decode(Double.self, forKey: .happiness)
        updatedAt = try c.decode(Date.self, forKey: .updatedAt)
        lastCared = try c.decode(Date.self, forKey: .lastCared)
        bornAt = try c.decode(Date.self, forKey: .bornAt)
        timesFed = try c.decodeIfPresent(Int.self, forKey: .timesFed) ?? 0
        timesPlayed = try c.decodeIfPresent(Int.self, forKey: .timesPlayed) ?? 0
        traits = try c.decodeIfPresent(PetTraits.self, forKey: .traits) ?? .random()
        want = try c.decodeIfPresent(PetWant.self, forKey: .want) ?? .chill
        thought = try c.decodeIfPresent(String.self, forKey: .thought) ?? ""
        awaySince = try c.decodeIfPresent(Date.self, forKey: .awaySince)
        charging = try c.decodeIfPresent(Bool.self, forKey: .charging) ?? false
        panicUntil = try c.decodeIfPresent(Date.self, forKey: .panicUntil)
        greet = try c.decodeIfPresent(GreetKind.self, forKey: .greet)
        greetUntil = try c.decodeIfPresent(Date.self, forKey: .greetUntil)
        trick = try c.decodeIfPresent(PetTrick.self, forKey: .trick)
        trickUntil = try c.decodeIfPresent(Date.self, forKey: .trickUntil)
        lastMoodDay = try c.decodeIfPresent(String.self, forKey: .lastMoodDay)
        birthday = try c.decodeIfPresent(String.self, forKey: .birthday)
        musicSince = try c.decodeIfPresent(Date.self, forKey: .musicSince)
        musicGraceUntil = try c.decodeIfPresent(Date.self, forKey: .musicGraceUntil)
        sleepTimerUntil = try c.decodeIfPresent(Date.self, forKey: .sleepTimerUntil)
        nowPlaying = try c.decodeIfPresent(NowPlaying.self, forKey: .nowPlaying)
        barkUntil = try c.decodeIfPresent(Date.self, forKey: .barkUntil)
    }
}

// MARK: - What the dog looks like right now

enum Hat: String, Hashable {
    case santa, party, headphones
}

enum Accessory: String, Hashable {
    case heart, zzz, bone, bolt, battery, house, sun, paw, star, diya, fireworks, note
}

/// The dog's coat changes with India's seasons.
enum Season: String, Hashable, CaseIterable {
    case winter, spring, summer, monsoon, autumn

    static func on(_ date: Date) -> Season {
        switch Calendar.current.component(.month, from: date) {
        case 12, 1, 2: return .winter
        case 3, 4: return .spring
        case 5, 6: return .summer
        case 7, 8, 9: return .monsoon
        default: return .autumn
        }
    }

    var coatName: String {
        switch self {
        case .winter: return "Fluffy winter coat"
        case .spring: return "Spring coat"
        case .summer: return "Sun-kissed summer coat"
        case .monsoon: return "Monsoon raincoat"
        case .autumn: return "Autumn coat"
        }
    }
}

struct PetPose: Hashable {
    var face: PetMood
    var season: Season = .winter
    var hat: Hat?
    var accessory: Accessory?
    var rotation: Double = 0
    var flipped = false
    var bubble: String?
    var label: String
}

/// Seasonal outfits: Santa hat in December, a diya at Diwali, fireworks at
/// New Year, and a party hat on your birthday and the dog's adoption day.
struct Festivity: Hashable {
    var hat: Hat?
    var decor: Accessory?
    var name: String?

    // Diwali (Lakshmi Puja) dates.
    private static let diwali = ["2026-11-08", "2027-10-29", "2028-10-17", "2029-11-05", "2030-10-26",
                                 "2031-11-14", "2032-11-02"]

    static func on(_ date: Date, birthday: String?, adoptedAt: Date) -> Festivity {
        let cal = Calendar.current
        let md = PetState.monthDay(date)
        let month = cal.component(.month, from: date)
        let day = cal.component(.day, from: date)

        if let birthday, md == birthday { return Festivity(hat: .party, decor: .star, name: "Your birthday") }
        if md == PetState.monthDay(adoptedAt), !cal.isDate(date, inSameDayAs: adoptedAt) {
            return Festivity(hat: .party, decor: .star, name: "Adoption day")
        }
        if (month == 12 && day == 31) || (month == 1 && day == 1) {
            return Festivity(hat: .party, decor: .fireworks, name: "New Year")
        }
        for key in diwali {
            let parts = key.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 3,
                  let d = cal.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { continue }
            let diff = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: date)).day ?? 99
            if abs(diff) <= 1 { return Festivity(hat: nil, decor: .diya, name: "Diwali") }
        }
        if month == 12 { return Festivity(hat: .santa, decor: nil, name: "December") }
        return Festivity()
    }
}

extension PetState {
    func festivity(at date: Date) -> Festivity {
        Festivity.on(date, birthday: birthday, adoptedAt: bornAt)
    }

    /// Everything the views need to draw the dog at a moment in time.
    func pose(at now: Date) -> PetPose {
        let base = mood(at: now)
        let fest = festivity(at: now)
        var p = PetPose(face: base, season: Season.on(now), hat: fest.hat,
                        accessory: Self.accessory(for: base), label: base.label)

        if let until = barkUntil, now < until {
            p.face = .hungry; p.bubble = "WOOF!"; p.accessory = .paw; p.label = "I'm here!"
            return p
        }

        if let trick, let until = trickUntil, now < until {
            switch trick {
            case .sit: p.face = .happy; p.accessory = .star; p.label = "Sitting nicely"
            case .speak: p.face = .hungry; p.accessory = nil; p.bubble = "WOOF!"; p.label = "Woof!"
            case .rollOver: p.face = .happy; p.rotation = 180; p.accessory = nil; p.label = "Rolling over"
            case .highFive: p.face = .happy; p.accessory = .paw; p.label = "High five!"
            case .spin: p.face = .happy; p.flipped = true; p.accessory = .star; p.label = "Spinning!"
            case .playDead: p.face = .sleepy; p.rotation = 90; p.accessory = nil; p.label = "Playing dead…"
            }
            return p
        }
        if let until = panicUntil, now < until, !charging {
            p.face = .hungry; p.accessory = .battery; p.label = "Low battery!"
            return p
        }
        if let greet, let until = greetUntil, now < until {
            p.face = .happy
            p.accessory = greet == .home ? .heart : .sun
            p.label = greet == .home ? "Welcome home!" : "Good morning!"
            return p
        }
        if let until = sleepTimerUntil, now < until {
            p.face = .sleepy; p.hat = .headphones; p.accessory = .note; p.label = "Bedtime tunes"
            return p
        }
        if isListening(at: now), base != .hungry {
            p.face = .happy; p.hat = .headphones; p.accessory = .note; p.label = "Vibing"
            if let song = song(at: now) {
                p.label = song.vibe.label
                switch song.vibe {
                case .headbang: p.flipped = Int(now.timeIntervalSince1970) % 2 == 0
                case .chill: p.face = .sleepy
                case .rap: p.bubble = "YO!"
                case .dance, .vibe: break
                }
            }
            return p
        }
        if charging, base != .hungry {
            p.face = .sleepy; p.accessory = .bolt; p.label = "Napping"
            return p
        }
        if awaySince != nil {
            p.accessory = .house
            p.label = "Waiting by the door"
            return p
        }
        if p.accessory == nil { p.accessory = fest.decor }
        return p
    }

    static func accessory(for mood: PetMood) -> Accessory? {
        switch mood {
        case .idle: return nil
        case .sleepy: return .zzz
        case .hungry: return .bone
        case .happy: return .heart
        }
    }
}
