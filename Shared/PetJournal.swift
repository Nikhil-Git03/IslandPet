import Foundation

/// Turns the event log into the diary, sleep guess, morning streak and mood
/// calendar. Pure functions, all on-device.
struct DayFacts {
    var day: Date
    var fed = 0
    var played = 0
    var wokeAt: Date?
    var sleep: (bed: Date, wake: Date)?
    var leftAt: Date?
    var backAt: Date?
    var awayMinutes = 0
    var mood: DayMood?
    var tricks: [PetTrick] = []
    var chargedNaps = 0
    var batteryScares = 0
    var musicMinutes = 0
    var sleepTimers = 0
    var songs: [String] = []          // "Title — Artist"

    var topArtist: String? {
        let artists = songs.compactMap { $0.components(separatedBy: " — ").last }.filter { !$0.isEmpty }
        let counts = Dictionary(artists.map { ($0, 1) }, uniquingKeysWith: +)
        return counts.max { $0.value < $1.value }?.key
    }

    var isEmpty: Bool {
        fed == 0 && played == 0 && wokeAt == nil && leftAt == nil && mood == nil && tricks.isEmpty
            && chargedNaps == 0 && musicMinutes == 0 && sleepTimers == 0 && songs.isEmpty
    }
}

enum PetJournal {
    static func events(on day: Date, from events: [PetEvent]) -> [PetEvent] {
        let cal = Calendar.current
        return events.filter { cal.isDate($0.at, inSameDayAs: day) }.sorted { $0.at < $1.at }
    }

    /// Guesses last night's sleep: the last time the charger went in the
    /// evening, up to the alarm being stopped in the morning.
    static func sleep(endingOn day: Date, events: [PetEvent]) -> (bed: Date, wake: Date)? {
        let cal = Calendar.current
        guard let wake = events.first(where: {
            $0.kind == .wokeUp && cal.isDate($0.at, inSameDayAs: day)
                && (3..<13).contains(cal.component(.hour, from: $0.at))
        })?.at else { return nil }
        let bed = events.last(where: {
            $0.kind == .chargerOn
                && $0.at < wake.addingTimeInterval(-3 * 3600)
                && $0.at > wake.addingTimeInterval(-14 * 3600)
        })?.at
        guard let bed else { return nil }
        return (bed, wake)
    }

    static func morningStreak(events: [PetEvent], now: Date) -> Int {
        let cal = Calendar.current
        let days = Set(events.filter { $0.kind == .wokeUp }.map { PetState.dayKey($0.at) })
        var day = now
        if !days.contains(PetState.dayKey(day)) {
            day = cal.date(byAdding: .day, value: -1, to: day) ?? day
        }
        var streak = 0
        while days.contains(PetState.dayKey(day)) {
            streak += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return streak
    }

    static func moods(events: [PetEvent]) -> [String: DayMood] {
        var result: [String: DayMood] = [:]
        for e in events where e.kind == .mood {
            if let note = e.note, let m = DayMood(rawValue: note) { result[PetState.dayKey(e.at)] = m }
        }
        return result
    }

    static func facts(for day: Date, events all: [PetEvent]) -> DayFacts {
        var f = DayFacts(day: day)
        var awayStart: Date?
        var musicStart: Date?
        for e in events(on: day, from: all) {
            switch e.kind {
            case .fed: f.fed += 1
            case .played: f.played += 1
            case .wokeUp: if f.wokeAt == nil { f.wokeAt = e.at }
            case .leftHome:
                if f.leftAt == nil { f.leftAt = e.at }
                awayStart = e.at
            case .arrivedHome:
                f.backAt = e.at
                if let start = awayStart { f.awayMinutes += Int(e.at.timeIntervalSince(start) / 60) }
                awayStart = nil
            case .mood: if let n = e.note { f.mood = DayMood(rawValue: n) }
            case .trick: if let n = e.note, let t = PetTrick(rawValue: n) { f.tricks.append(t) }
            case .chargerOn: f.chargedNaps += 1
            case .batteryLow: f.batteryScares += 1
            case .chargerOff: break
            case .musicOn: if musicStart == nil { musicStart = e.at }
            case .musicOff:
                if let start = musicStart { f.musicMinutes += Int(e.at.timeIntervalSince(start) / 60) }
                musicStart = nil
            case .sleepTimer: f.sleepTimers += 1
            case .song: if let n = e.note { f.songs.append(n) }
            }
        }
        f.sleep = sleep(endingOn: day, events: all)
        return f
    }

    static func time(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }

    static func duration(minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        return h > 0 ? "\(h)h \(m)m" : "\(m)m"
    }

    /// Plain facts, used as the only input for the optional on-device AI voice.
    static func factLines(_ f: DayFacts) -> [String] {
        var lines: [String] = []
        if let w = f.wokeAt { lines.append("The human woke up at \(time(w)).") }
        if let s = f.sleep { lines.append("The human slept about \(duration(minutes: Int(s.wake.timeIntervalSince(s.bed) / 60))).") }
        if let l = f.leftAt { lines.append("The human left home at \(time(l)).") }
        if f.awayMinutes > 0 { lines.append("The dog waited by the door for \(duration(minutes: f.awayMinutes)).") }
        if let b = f.backAt { lines.append("The human came home at \(time(b)).") }
        if f.fed > 0 { lines.append("The dog got \(f.fed) snack(s).") }
        if f.played > 0 { lines.append("They played \(f.played) time(s).") }
        if !f.tricks.isEmpty { lines.append("The dog did these tricks: \(f.tricks.map(\.title).joined(separator: ", ")).") }
        if f.chargedNaps > 0 { lines.append("The dog napped while the phone charged.") }
        if f.batteryScares > 0 { lines.append("The battery got scarily low.") }
        if f.musicMinutes > 0 { lines.append("They listened to music together for \(duration(minutes: f.musicMinutes)).") }
        if f.sleepTimers > 0 { lines.append("The human fell asleep to music.") }
        if !f.songs.isEmpty { lines.append("They heard \(f.songs.count) song(s) on Apple Music.") }
        if let a = f.topArtist { lines.append("The most played artist today was \(a).") }
        if let m = f.mood { lines.append("The human said their day was \(m.rawValue).") }
        return lines
    }

    /// The diary entry, written in the dog's voice, without any AI.
    static func templateDiary(_ f: DayFacts, name: String) -> String {
        guard !f.isEmpty else { return "Quiet day. I mostly napped and thought about bones." }
        var s: [String] = []
        if let w = f.wokeAt { s.append("You woke up at \(time(w)), so I did too.") }
        if let sl = f.sleep { s.append("I think you slept about \(duration(minutes: Int(sl.wake.timeIntervalSince(sl.bed) / 60))).") }
        if let l = f.leftAt {
            if f.awayMinutes > 0 {
                s.append("You left at \(time(l)) and I waited by the door for \(duration(minutes: f.awayMinutes)).")
            } else {
                s.append("You left at \(time(l)). I'm still keeping watch.")
            }
        }
        if let b = f.backAt { s.append("You came back at \(time(b)) and my tail went wild!") }
        if f.fed > 0 { s.append(f.fed == 1 ? "I got a snack." : "I got \(f.fed) snacks. Delicious.") }
        if f.played > 0 { s.append(f.played == 1 ? "We played once." : "We played \(f.played) times!") }
        if let t = f.tricks.last { s.append("I showed off my \(t.title.lowercased()).") }
        if f.batteryScares > 0 { s.append("The battery got scary low. Please charge me sooner!") }
        if f.chargedNaps > 0 { s.append("We napped together while the phone charged.") }
        if f.musicMinutes > 0 { s.append("We vibed to music for \(duration(minutes: f.musicMinutes)). 🎧") }
        if f.sleepTimers > 0 { s.append("You fell asleep to music. I wore my headphones too.") }
        if !f.songs.isEmpty {
            let top = f.topArtist.map { " Top artist: \($0)." } ?? ""
            s.append("We heard \(f.songs.count) song\(f.songs.count == 1 ? "" : "s") together.\(top)")
        }
        if let m = f.mood {
            switch m {
            case .great: s.append("You said today was great. Best news ever.")
            case .okay: s.append("You said today was okay. I'll take okay.")
            case .rough: s.append("You said today was rough. Tomorrow I'll wag extra hard.")
            }
        }
        return s.joined(separator: " ")
    }
}
