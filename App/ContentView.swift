import ActivityKit
import SwiftUI

@MainActor
final class PetViewModel: ObservableObject {
    @Published var pet: PetState = PetEngine.current()
    @Published var summonedAt: Date?
    @Published var error: String?

    func reload() {
        pet = PetEngine.current()
        summonedAt = PetEngine.liveActivity?.attributes.summonedAt
    }

    var isLive: Bool { summonedAt != nil }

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

    func feed() { Task { pet = await PetEngine.apply { $0.fed(at: $1) } } }
    func play() { Task { pet = await PetEngine.apply { $0.played(at: $1) } } }

    func rename(_ name: String) {
        let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(14))
        guard !trimmed.isEmpty, trimmed != pet.name else { return }
        Task {
            pet = await PetEngine.apply { pet, now in
                var p = pet.settled(at: now)
                p.name = trimmed
                return p
            }
        }
    }

    /// Called whenever the app comes to the front.
    func onForeground(autoSummon: Bool) {
        reload()
        if autoSummon, !isLive, PetEngine.activitiesEnabled {
            summon()
        } else if isLive {
            Task { await PetEngine.refresh(); reload() }
        }
    }
}

struct ContentView: View {
    @StateObject private var model = PetViewModel()
    @AppStorage("autoSummon") private var autoSummon = true
    @Environment(\.scenePhase) private var scenePhase
    @State private var nameDraft = ""
    @FocusState private var nameFocused: Bool

    private let fur = Color(hex: 0xF5A142)
    private let pink = Color(hex: 0xFF5C8A)

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let now = timeline.date
            let mood = model.pet.mood(at: now)
            ScrollView {
                VStack(spacing: 22) {
                    petStage(mood: mood, now: now)
                    nameField
                    stats(now: now)
                    summonCard(now: now)
                    careButtons
                    Toggle("Auto-summon when I open the app", isOn: $autoSummon)
                        .font(.system(.footnote, design: .monospaced))
                        .tint(fur)
                        .padding(.horizontal, 4)
                }
                .padding(20)
            }
        }
        .background(Color.black.ignoresSafeArea())
        .foregroundStyle(.white)
        .onAppear {
            model.onForeground(autoSummon: autoSummon)
            nameDraft = model.pet.name
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.onForeground(autoSummon: autoSummon)
                if !nameFocused { nameDraft = model.pet.name }
            }
        }
        .alert("IslandPet", isPresented: Binding(get: { model.error != nil },
                                                set: { if !$0 { model.error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.error ?? "")
        }
    }

    private func petStage(mood: PetMood, now: Date) -> some View {
        // Gentle 2-frame bob in the app (the island itself is static).
        let up = Int(now.timeIntervalSince1970) % 2 == 0
        return VStack(spacing: 10) {
            PetSpriteView(mood: mood)
                .frame(width: 150, height: 150)
                .offset(y: up ? -3 : 3)
                .animation(.easeInOut(duration: 0.5), value: up)
                .frame(height: 180)
            Text(mood.label.uppercased())
                .font(.system(.caption, design: .monospaced).weight(.bold))
                .foregroundStyle(fur)
                .tracking(3)
        }
        .padding(.top, 20)
    }

    private var nameField: some View {
        TextField("Name your pet", text: $nameDraft)
            .font(.system(.title2, design: .monospaced).weight(.bold))
            .multilineTextAlignment(.center)
            .submitLabel(.done)
            .focused($nameFocused)
            .onSubmit { model.rename(nameDraft) }
            .onChange(of: nameFocused) { _, focused in
                if !focused { model.rename(nameDraft) }
            }
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.06)))
    }

    private func stats(now: Date) -> some View {
        VStack(spacing: 12) {
            StatBar(label: "HUNGER", value: model.pet.hunger(at: now), color: fur)
            StatBar(label: "JOY", value: model.pet.happiness(at: now), color: pink)
            HStack {
                StatChip(title: "AGE", value: model.pet.ageText(at: now))
                StatChip(title: "FED", value: "\(model.pet.timesFed)")
                StatChip(title: "PLAYED", value: "\(model.pet.timesPlayed)")
            }
        }
    }

    private func summonCard(now: Date) -> some View {
        VStack(spacing: 10) {
            Button(action: model.summon) {
                Label(model.isLive ? "Re-summon" : "Summon to Island", systemImage: "sparkles")
                    .font(.system(.title3, design: .monospaced).weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(fur)
            .foregroundStyle(.black)

            if let start = model.summonedAt {
                let end = start.addingTimeInterval(PetEngine.maxLifetime)
                HStack(spacing: 4) {
                    Text("In the island · leaves in")
                    if end > now {
                        Text(timerInterval: now...end, countsDown: true)
                            .monospacedDigit()
                    } else {
                        Text("a moment")
                    }
                }
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                Button("Send back to app", role: .destructive, action: model.dismiss)
                    .font(.system(.caption, design: .monospaced))
            } else {
                Text("Not in the island right now")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var careButtons: some View {
        HStack(spacing: 12) {
            Button(action: model.feed) {
                Label("Feed", systemImage: "fork.knife").frame(maxWidth: .infinity)
            }
            .tint(fur)
            Button(action: model.play) {
                Label("Play", systemImage: "tennisball.fill").frame(maxWidth: .infinity)
            }
            .tint(pink)
        }
        .buttonStyle(.bordered)
        .font(.system(.body, design: .monospaced).weight(.bold))
    }
}

private struct StatBar: View {
    let label: String
    let value: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                Spacer()
                Text("\(Int(value.rounded()))")
            }
            .font(.system(.caption, design: .monospaced).weight(.bold))
            .foregroundStyle(.secondary)
            // Chunky pixel-style bar: 20 segments.
            HStack(spacing: 2) {
                ForEach(0..<20, id: \.self) { i in
                    Rectangle()
                        .fill(Double(i) < value / 5 ? color : Color.white.opacity(0.08))
                }
            }
            .frame(height: 10)
        }
    }
}

private struct StatChip: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(title).font(.system(.caption2, design: .monospaced)).foregroundStyle(.secondary)
            Text(value).font(.system(.callout, design: .monospaced).weight(.bold))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.06)))
    }
}
