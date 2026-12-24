import ActivityKit
import SwiftUI

struct ContentView: View {
    @StateObject private var model = PetViewModel()
    @AppStorage("autoSummon") private var autoSummon = true
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            PetTab(model: model, autoSummon: $autoSummon)
                .tabItem { Label("Pet", systemImage: "pawprint.fill") }
            SensesView(model: model)
                .tabItem { Label("Senses", systemImage: "dot.radiowaves.left.and.right") }
            JournalView(model: model)
                .tabItem { Label("Journal", systemImage: "book.closed.fill") }
            SettingsView(model: model)
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
        .tint(Theme.fur)
        .onAppear { model.onForeground(autoSummon: autoSummon) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.onForeground(autoSummon: autoSummon) }
        }
        .alert("IslandPet", isPresented: Binding(get: { model.error != nil },
                                                set: { if !$0 { model.error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.error ?? "")
        }
    }
}

struct PetTab: View {
    @ObservedObject var model: PetViewModel
    @Binding var autoSummon: Bool
    @State private var nameDraft = ""
    @FocusState private var nameFocused: Bool
    @State private var postcard: UIImage?

    var body: some View {
        // The screen refreshes every 30 s; only the little dog bobs every second.
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            let now = timeline.date
            let pose = model.pet.pose(at: now)
            ScrollView {
                VStack(spacing: 18) {
                    stage(pose: pose, now: now)
                    nameField
                    stats(now: now)
                    summonCard(now: now)
                    careButtons
                    tricks(now: now)
                    Button {
                        postcard = Postcard.render(pet: model.pet,
                                                   line: model.pet.thought,
                                                   streak: PetJournal.morningStreak(events: model.events, now: now))
                    } label: {
                        Label("Make a postcard", systemImage: "photo.on.rectangle.angled")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .font(Theme.mono(.body, .bold))
                    Toggle("Auto-summon when I open the app", isOn: $autoSummon)
                        .font(Theme.mono(.footnote))
                        .tint(Theme.fur)
                        .padding(.horizontal, 4)
                }
                .padding(20)
            }
        }
        .background(Color.black.ignoresSafeArea())
        .foregroundStyle(.white)
        .onAppear { nameDraft = model.pet.name }
        .onChange(of: model.pet.name) { _, name in if !nameFocused { nameDraft = name } }
        .sheet(isPresented: Binding(get: { postcard != nil }, set: { if !$0 { postcard = nil } })) {
            if let postcard { PostcardSheet(image: postcard) }
        }
    }

    private func stage(pose: PetPose, now: Date) -> some View {
        // Gentle 2-frame bob in the app (the island itself is static).
        // Battery saver keeps the dog still.
        return VStack(spacing: 10) {
            TimelineView(.periodic(from: .now, by: PowerSaver.on ? 3600 : 1)) { tick in
                let up = !PowerSaver.on && Int(tick.date.timeIntervalSince1970) % 2 == 0
                PetSpriteView(pose: pose)
                    .frame(width: 150, height: 188)
                    .offset(y: up ? -3 : 3)
                    .animation(.easeInOut(duration: 0.5), value: up)
            }
            .frame(height: 200)
            Text(pose.label.uppercased())
                .font(Theme.mono(.caption, .bold))
                .foregroundStyle(Theme.fur)
                .tracking(3)
            if !model.pet.thought.isEmpty {
                Text("💭 \(model.pet.thought)")
                    .font(Theme.mono(.callout))
                    .italic()
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
            }
            Text("\(model.pet.want.label) · \(model.aiAvailable ? "🧠 Apple Intelligence (on-device)" : "🧠 built-in brain")")
                .font(Theme.mono(.caption2))
                .foregroundStyle(.secondary)
        }
        .padding(.top, 12)
    }

    private var nameField: some View {
        TextField("Name your pet", text: $nameDraft)
            .font(Theme.mono(.title2, .bold))
            .multilineTextAlignment(.center)
            .submitLabel(.done)
            .focused($nameFocused)
            .onSubmit { model.rename(nameDraft) }
            .onChange(of: nameFocused) { _, focused in
                if !focused { model.rename(nameDraft) }
            }
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
    }

    private func stats(now: Date) -> some View {
        VStack(spacing: 12) {
            StatBar(label: "HUNGER", value: model.pet.hunger(at: now), color: Theme.fur)
            StatBar(label: "JOY", value: model.pet.happiness(at: now), color: Theme.pink)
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
                    .font(Theme.mono(.title3, .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.fur)
            .foregroundStyle(.black)

            if let start = model.summonedAt {
                let end = start.addingTimeInterval(PetEngine.maxLifetime)
                HStack(spacing: 4) {
                    Text("In the island · leaves in")
                    if end > now {
                        Text(timerInterval: now...end, countsDown: true).monospacedDigit()
                    } else {
                        Text("a moment")
                    }
                }
                .font(Theme.mono(.caption))
                .foregroundStyle(.secondary)
                Button("Send back to app", role: .destructive, action: model.dismiss)
                    .font(Theme.mono(.caption))
            } else {
                Text("Not in the island right now")
                    .font(Theme.mono(.caption))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var careButtons: some View {
        HStack(spacing: 12) {
            Button(action: model.feed) {
                Label("Feed", systemImage: "fork.knife").frame(maxWidth: .infinity)
            }
            .tint(Theme.fur)
            Button(action: model.play) {
                Label("Play", systemImage: "tennisball.fill").frame(maxWidth: .infinity)
            }
            .tint(Theme.pink)
        }
        .buttonStyle(.bordered)
        .font(Theme.mono(.body, .bold))
    }

    private func tricks(now: Date) -> some View {
        Card("Tricks · say \"Hey Siri, tell IslandPet to …\"") {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(PetTrick.allCases, id: \.self) { t in
                    let unlocked = t.isUnlocked(for: model.pet, at: now)
                    Button {
                        model.trick(t)
                    } label: {
                        VStack(spacing: 2) {
                            Text(unlocked ? t.title : "🔒").font(Theme.mono(.caption, .bold))
                            if !unlocked {
                                Text("day \(t.requirement.days)").font(Theme.mono(.caption2)).foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 36)
                    }
                    .buttonStyle(.bordered)
                    .disabled(!unlocked)
                }
            }
        }
    }
}
