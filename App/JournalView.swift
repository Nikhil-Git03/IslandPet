import SwiftUI

struct JournalView: View {
    @ObservedObject var model: PetViewModel
    @State private var entries: [(day: Date, text: String)] = []

    private var now: Date { .now }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Journal")
                    .font(Theme.mono(.largeTitle, .heavy))
                checkIn
                lastNight
                moodCalendar
                diary
            }
            .padding(20)
        }
        .background(Color.black.ignoresSafeArea())
        .foregroundStyle(.white)
        .task(id: model.events.count) { await loadDiary() }
    }

    // MARK: Check-in

    private var checkIn: some View {
        let today = PetJournal.moods(events: model.events)[PetState.dayKey(now)]
        return Card("How was today?") {
            if let today {
                Text("You said: \(today.emoji) \(today.rawValue). \(model.pet.name) remembers.")
                    .font(Theme.mono(.callout))
            } else {
                HStack(spacing: 12) {
                    ForEach(DayMood.allCases, id: \.self) { m in
                        Button {
                            model.logMood(m)
                        } label: {
                            VStack {
                                Text(m.emoji).font(.largeTitle)
                                Text(m.rawValue).font(Theme.mono(.caption2))
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                Text("After 6 PM \(model.pet.name) also asks in the Dynamic Island.")
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Sleep & streak

    private var lastNight: some View {
        let sleep = PetJournal.sleep(endingOn: now, events: model.events)
        let streak = PetJournal.morningStreak(events: model.events, now: now)
        let todayFacts = PetJournal.facts(for: now, events: model.events)
        return Card("Last night & today") {
            HStack {
                StatChip(title: "😴 SLEPT",
                         value: sleep.map { PetJournal.duration(minutes: Int($0.wake.timeIntervalSince($0.bed) / 60)) } ?? "–")
                StatChip(title: "☀️ STREAK", value: "\(streak) day\(streak == 1 ? "" : "s")")
                StatChip(title: "🚪 AWAY", value: todayFacts.awayMinutes > 0 ? PetJournal.duration(minutes: todayFacts.awayMinutes) : "–")
            }
            Text("Sleep is guessed from the Charger and Alarm senses: plugged in at night → alarm stopped in the morning.")
                .font(Theme.mono(.caption2))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Mood calendar (last 5 weeks)

    private var moodCalendar: some View {
        let moods = PetJournal.moods(events: model.events)
        let cal = Calendar.current
        let days: [Date] = (0..<35).reversed().compactMap { cal.date(byAdding: .day, value: -$0, to: now) }
        return Card("Mood calendar") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(days, id: \.self) { day in
                    let m = moods[PetState.dayKey(day)]
                    RoundedRectangle(cornerRadius: 4)
                        .fill(color(for: m))
                        .aspectRatio(1, contentMode: .fit)
                        .overlay {
                            Text(m?.emoji ?? "\(cal.component(.day, from: day))")
                                .font(.system(size: m == nil ? 9 : 14, design: .monospaced))
                                .foregroundStyle(.white.opacity(m == nil ? 0.35 : 1))
                        }
                }
            }
            HStack(spacing: 12) {
                ForEach(DayMood.allCases, id: \.self) { m in
                    Label { Text(m.rawValue) } icon: { Circle().fill(color(for: m)).frame(width: 8) }
                }
            }
            .font(Theme.mono(.caption2))
            .foregroundStyle(.secondary)
        }
    }

    private func color(for mood: DayMood?) -> Color {
        switch mood {
        case .great: return Theme.fur.opacity(0.85)
        case .okay: return Color(hex: 0x4FC3F7).opacity(0.6)
        case .rough: return Color(hex: 0xA9B2FF).opacity(0.5)
        case nil: return Color.white.opacity(0.05)
        }
    }

    // MARK: Diary

    private var diary: some View {
        Card("\(model.pet.name)'s diary") {
            if entries.isEmpty {
                ProgressView().frame(maxWidth: .infinity)
            }
            ForEach(entries, id: \.day) { entry in
                VStack(alignment: .leading, spacing: 4) {
                    Text(Calendar.current.isDateInToday(entry.day) ? "TODAY SO FAR"
                         : entry.day.formatted(.dateTime.weekday(.wide).day().month()).uppercased())
                        .font(Theme.mono(.caption2, .bold))
                        .foregroundStyle(Theme.fur)
                    Text(entry.text).font(Theme.mono(.callout))
                }
                .padding(.vertical, 4)
            }
            Text(model.aiAvailable ? "Written on-device by Apple Intelligence from what \(model.pet.name) sensed."
                                   : "Written by \(model.pet.name) from what it sensed today.")
                .font(Theme.mono(.caption2))
                .foregroundStyle(.secondary)
        }
    }

    private func loadDiary() async {
        let cal = Calendar.current
        var result: [(Date, String)] = []
        for offset in 0..<7 {
            guard let day = cal.date(byAdding: .day, value: -offset, to: .now) else { continue }
            let started = cal.startOfDay(for: model.pet.bornAt)
            if day < started { break }
            result.append((day, await model.diary(for: day)))
        }
        entries = result.map { (day: $0.0, text: $0.1) }
    }
}
