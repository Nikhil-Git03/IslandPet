import Foundation

/// The four moods the cat can be in.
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

    // Tuning
    static let hungerPerHour = 12.0          // ~5.5 h from full to hungry
    static let happinessLossPerHour = 6.0
    static let hungryThreshold = 65.0
    static let sleepyHappiness = 25.0
    static let happyWindow: TimeInterval = 15 * 60
    static let nightStartHour = 23
    static let nightEndHour = 7

    static func newborn(name: String = "Mochi", at date: Date = .now) -> PetState {
        PetState(name: name, hunger: 20, happiness: 70, updatedAt: date,
                 lastCared: .distantPast, bornAt: date, timesFed: 0, timesPlayed: 0)
    }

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

    /// When hunger crosses the "hungry" line, if it hasn't already.
    var hungryAt: Date? {
        guard hunger < Self.hungryThreshold else { return nil }
        let h = (Self.hungryThreshold - hunger) / Self.hungerPerHour
        return updatedAt.addingTimeInterval(h * 3600)
    }

    /// Next moment the displayed mood could change on its own. Used as the
    /// Live Activity's stale date so the system re-renders it then.
    func nextMoodChange(after date: Date) -> Date? {
        var candidates: [Date] = []
        if let hungryAt { candidates.append(hungryAt) }
        candidates.append(lastCared.addingTimeInterval(Self.happyWindow))
        if happiness > Self.sleepyHappiness {
            let h = (happiness - Self.sleepyHappiness) / Self.happinessLossPerHour
            candidates.append(updatedAt.addingTimeInterval(h * 3600))
        }
        let cal = Calendar.current
        for hour in [Self.nightStartHour, Self.nightEndHour] {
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

    func ageText(at date: Date) -> String {
        let days = Calendar.current.dateComponents([.day], from: bornAt, to: date).day ?? 0
        return days == 1 ? "1 day" : "\(days) days"
    }
}
