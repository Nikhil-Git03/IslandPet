import ActivityKit
import SwiftUI

@MainActor
final class PetViewModel: ObservableObject {
    @Published var pet: PetState = PetEngine.current()
    @Published var summonedAt: Date?
    @Published var events: [PetEvent] = EventLog.all()
    @Published var diaries: [String: String] = PetStore.read([String: String].self, "diary.json") ?? [:]
    @Published var error: String?
    @Published var notificationsOn = PetNotifier.enabled
    @Published var musicAccess = NowPlayingReader.authorized

    let aiAvailable = PetVoice.isAvailable

    func reload() {
        pet = PetEngine.current()
        summonedAt = PetEngine.liveActivity?.attributes.summonedAt
        events = EventLog.all()
    }

    var isLive: Bool { summonedAt != nil }

    private func run(event: PetEventKind? = nil, note: String? = nil, spontaneous: Bool = true,
                     _ change: @escaping (PetState, Date) -> PetState) {
        Task {
            pet = await PetEngine.apply(event: event, note: note, spontaneous: spontaneous, change)
            events = EventLog.all()
        }
    }

    // MARK: Island

    func summon() {
        guard PetEngine.activitiesEnabled else {
            error = "Live Activities are turned off for IslandPet. Turn them on in Settings › IslandPet."
            return
        }
        Task {
            do {
                try await PetEngine.summon()
                reload()
            } catch {
                self.error = "Couldn't summon: \(error.localizedDescription)"
            }
        }
    }

    func dismiss() {
        Task { await PetEngine.dismiss(); reload() }
    }

    // MARK: Care, tricks, mood

    func feed() { run(event: .fed) { $0.fed(at: $1) } }
    func play() { run(event: .played) { $0.played(at: $1) } }

    func trick(_ t: PetTrick) {
        run(event: .trick, note: t.rawValue, spontaneous: false) { pet, now in
            var s = pet.doingTrick(t, at: now)
            s.thought = t.reaction
            return s
        }
    }

    func logMood(_ m: DayMood) {
        run(event: .mood, note: m.rawValue, spontaneous: false) { $0.loggedMood(m, at: $1) }
    }

    func rename(_ name: String) {
        let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(14))
        guard !trimmed.isEmpty, trimmed != pet.name else { return }
        run { pet, now in
            var p = pet.settled(at: now)
            p.name = trimmed
            return p
        }
    }

    func setBirthday(_ date: Date?) {
        run { pet, now in
            var p = pet.settled(at: now)
            p.birthday = date.map(PetState.monthDay)
            return p
        }
    }

    /// For the "Try it" buttons on the Senses screen.
    func simulate(_ kind: PetEventKind) {
        switch kind {
        case .leftHome: run(event: kind) { $0.leftHome(at: $1) }
        case .arrivedHome: run(event: kind) { $0.arrivedHome(at: $1) }
        case .wokeUp: run(event: kind) { $0.wokeUp(at: $1) }
        case .chargerOn: run(event: kind) { $0.charger(connected: true, at: $1) }
        case .chargerOff: run(event: kind) { $0.charger(connected: false, at: $1) }
        case .batteryLow: run(event: kind) { $0.batteryLow(at: $1) }
        case .musicOn: run(event: kind) { $0.musicStarted(at: $1) }
        case .musicOff: run(event: kind) { $0.musicStopped(at: $1) }
        case .sleepTimer: run(event: kind, note: "30") { $0.sleepTimer(minutes: 30, at: $1) }
        default: break
        }
    }

    // MARK: Lifecycle

    /// Called whenever the app comes to the front.
    func onForeground(autoSummon: Bool) {
        reload()
        followMusic()
        if autoSummon, !isLive, PetEngine.activitiesEnabled {
            summon()
        } else if isLive {
            Task { await PetEngine.refresh(); reload() }
        }
        Task { await think() }
    }

    /// Lets the on-device Apple Intelligence voice (if available) rephrase
    /// the dog's current thought.
    func think() async {
        // The on-device model is the heaviest thing IslandPet does: at most
        // one new thought every 30 minutes, and none in Battery saver.
        let lastKey = "lastAIThought"
        let last = UserDefaults.standard.double(forKey: lastKey)
        guard aiAvailable, !PowerSaver.on,
              Date().timeIntervalSince1970 - last > 30 * 60 else { return }
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastKey)
        let snapshot = PetEngine.current()
        guard let line = await PetVoice.thought(for: snapshot, at: .now) else { return }
        pet = await PetEngine.apply(spontaneous: false) { pet, now in
            var p = pet.settled(at: now)
            p.thought = line
            return p
        }
    }

    // MARK: Journal

    func diary(for day: Date) async -> String {
        let key = PetState.dayKey(day)
        let isToday = Calendar.current.isDateInToday(day)
        if !isToday, let cached = diaries[key] { return cached }

        let facts = PetJournal.facts(for: day, events: events)
        var text = PetJournal.templateDiary(facts, name: pet.name)
        let useAI = !PowerSaver.on
        if !isToday, !facts.isEmpty, useAI,
           let ai = await PetVoice.diary(name: pet.name, facts: PetJournal.factLines(facts)) {
            text = ai
        }
        if !isToday, useAI || facts.isEmpty {
            diaries[key] = text
            PetStore.write(diaries, "diary.json")
        }
        return text
    }

    // MARK: Lost & found

    func bark() {
        Task {
            pet = await PetEngine.apply(spontaneous: false) { pet, now in
                var s = pet.settled(at: now)
                s.barkUntil = now.addingTimeInterval(20)
                s.thought = "WOOF! WOOF! I'm over here!"
                return s
            }
            await Barker.bark()
        }
    }

    // MARK: Apple Music

    func enableMusic() {
        Task {
            musicAccess = await NowPlayingReader.requestAccess()
            if musicAccess { followMusic() }
            if !musicAccess && !NowPlayingReader.notDetermined {
                error = "Apple Music access is off. Turn on Settings › IslandPet › Media & Apple Music."
            }
        }
    }

    @Published var liveSongSync = UserDefaults.standard.bool(forKey: MusicSync.enabledKey)

    // MARK: Battery saver

    @Published var batterySaver = PowerSaver.userOn

    func setBatterySaver(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: PowerSaver.key)
        batterySaver = on
        if PowerSaver.on { MusicSync.stop() } else { MusicSync.start() }
        scheduleRefresh()
    }

    /// Update the island the moment the song changes (while the app is open,
    /// or in the background too when Live song sync is on).
    func followMusic() {
        musicAccess = NowPlayingReader.authorized
        MusicSync.onUpdate = { [weak self] pet in
            self?.pet = pet
            self?.events = EventLog.all()
        }
        MusicSync.start()
    }

    func setLiveSongSync(_ on: Bool) {
        MusicSync.setEnabled(on)
        liveSongSync = on
        followMusic()
    }

    // MARK: Settings

    func setNotifications(_ on: Bool) {
        Task { notificationsOn = await PetNotifier.setEnabled(on, pet: pet) }
    }

    func eraseEverything() {
        Task {
            await PetEngine.eraseAll()
            diaries = [:]
            notificationsOn = false
            reload()
        }
    }
}
