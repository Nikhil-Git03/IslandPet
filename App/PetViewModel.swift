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
        default: break
        }
    }

    // MARK: Lifecycle

    /// Called whenever the app comes to the front.
    func onForeground(autoSummon: Bool) {
        reload()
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
        guard aiAvailable else { return }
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
        if !isToday, !facts.isEmpty,
           let ai = await PetVoice.diary(name: pet.name, facts: PetJournal.factLines(facts)) {
            text = ai
        }
        if !isToday {
            diaries[key] = text
            PetStore.write(diaries, "diary.json")
        }
        return text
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
