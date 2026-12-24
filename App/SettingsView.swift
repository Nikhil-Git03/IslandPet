import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: PetViewModel
    @State private var hasBirthday = false
    @State private var birthday = Date()
    @State private var confirmErase = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Settings")
                    .font(Theme.mono(.largeTitle, .heavy))

                Card("Your birthday") {
                    Toggle("Party hat on my birthday", isOn: $hasBirthday)
                        .tint(Theme.fur)
                    if hasBirthday {
                        DatePicker("Birthday", selection: $birthday, displayedComponents: .date)
                    }
                    Text("Only the day and month are kept. \(model.pet.name) also wears a party hat on its adoption day, a Santa hat in December, fireworks at New Year and a diya at Diwali.")
                        .font(Theme.mono(.caption2))
                        .foregroundStyle(.secondary)
                }
                .onChange(of: hasBirthday) { _, on in model.setBirthday(on ? birthday : nil) }
                .onChange(of: birthday) { _, d in if hasBirthday { model.setBirthday(d) } }

                Card("Apple Music") {
                    if model.musicAccess {
                        Label("\(model.pet.name) can see what's playing", systemImage: "checkmark.circle.fill")
                            .font(Theme.mono(.callout, .bold))
                            .foregroundStyle(.green)
                    } else {
                        Button {
                            model.enableMusic()
                        } label: {
                            Label("Let \(model.pet.name) see what's playing", systemImage: "music.note")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.fur)
                        .foregroundStyle(.black)
                    }
                    Text("Shows the song in the island, dances to the genre and adds your top artist to the diary. Read on this phone only; works with the Apple Music app (not Spotify).")
                        .font(Theme.mono(.caption2))
                        .foregroundStyle(.secondary)
                    if model.musicAccess {
                        Toggle("Live song sync", isOn: Binding(get: { model.liveSongSync },
                                                               set: { model.setLiveSongSync($0) }))
                            .tint(Theme.fur)
                        Text("Follows every skip, even from the Lock Screen. While Apple Music plays, IslandPet stays awake in the background by mixing in silent audio (it never pauses your music). This is the one setting that uses noticeable battery: leave it off unless you skip songs from the Lock Screen a lot. Sleeps 30 s after the music stops and pauses in Battery saver.")
                            .font(Theme.mono(.caption2))
                            .foregroundStyle(.secondary)
                    }
                }

                Card("Battery saver") {
                    Toggle("Battery saver", isOn: Binding(get: { model.batterySaver },
                                                          set: { model.setBatterySaver($0) }))
                        .tint(Theme.fur)
                    if PowerSaver.lowPowerMode {
                        Label("On automatically: iPhone Low Power Mode is on", systemImage: "battery.25")
                            .font(Theme.mono(.caption, .bold))
                            .foregroundStyle(.yellow)
                    }
                    Text("Pauses Live song sync, Apple Intelligence thoughts and the idle animation, and checks in less often. Feeding, playing, senses, the song in the island and Lost & found keep working. Turns on by itself whenever Low Power Mode is on.")
                        .font(Theme.mono(.caption2))
                        .foregroundStyle(.secondary)
                }

                Card("Lost & found") {
                    Text("Can't find your phone? Say \"Hey Siri, where's IslandPet?\" and \(model.pet.name) barks out loud, even on silent.")
                        .font(Theme.mono(.caption))
                    Button {
                        model.bark()
                    } label: {
                        Label("Test the bark", systemImage: "speaker.wave.3.fill")
                    }
                    .buttonStyle(.bordered)
                    Text("Tip: in the Shortcuts app you can also put \"Find My Phone (Bark)\" on your Action button.")
                        .font(Theme.mono(.caption2))
                        .foregroundStyle(.secondary)
                }

                Card("Messages from \(model.pet.name)") {
                    Toggle("Let \(model.pet.name) send notifications", isOn: Binding(
                        get: { model.notificationsOn },
                        set: { model.setNotifications($0) }))
                        .tint(Theme.fur)
                    Text("At most a \"I'm hungry\" and an \"I miss you\" note, scheduled on the phone itself. Off by default.")
                        .font(Theme.mono(.caption2))
                        .foregroundStyle(.secondary)
                }

                Card("Privacy & security") {
                    privacyRow("wifi.slash", "No internet", "IslandPet contains no networking code at all. The build fails automatically if any is ever added.")
                    privacyRow("cpu", "On-device mind", model.aiAvailable
                               ? "Thoughts and diary are written by Apple Intelligence's on-device model. Nothing is sent to any server."
                               : "Thoughts come from a built-in rule brain. If Apple Intelligence is available, it's used on-device only.")
                    privacyRow("hand.raised.fill", "Can't act on its own", "The mind can only pick a mood, a thought, or a trick it knows. It can't open apps, read data or contact anyone.")
                    privacyRow("lock.fill", "Encrypted on this phone", "Your pet, diary and moods are stored with iOS Data Protection in the app's private sandbox.")
                    privacyRow("eye.slash.fill", "You choose the senses", "It only learns about events your own Shortcuts automations report.")
                }

                Card("Data") {
                    Text("\(model.events.count) events stored on this phone.")
                        .font(Theme.mono(.caption))
                        .foregroundStyle(.secondary)
                    Button("Erase everything and adopt a new puppy", role: .destructive) {
                        confirmErase = true
                    }
                    .font(Theme.mono(.callout, .bold))
                }
            }
            .padding(20)
        }
        .background(Color.black.ignoresSafeArea())
        .foregroundStyle(.white)
        .onAppear(perform: loadBirthday)
        .confirmationDialog("Erase \(model.pet.name), the diary, moods and all events? This can't be undone.",
                            isPresented: $confirmErase, titleVisibility: .visible) {
            Button("Erase everything", role: .destructive) { model.eraseEverything() }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func loadBirthday() {
        guard let md = model.pet.birthday else { hasBirthday = false; return }
        let parts = md.split(separator: "-").compactMap { Int($0) }
        let year = Calendar.current.component(.year, from: .now)
        if parts.count == 2,
           let d = Calendar.current.date(from: DateComponents(year: year, month: parts[0], day: parts[1])) {
            birthday = d
            hasBirthday = true
        }
    }

    private func privacyRow(_ icon: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).foregroundStyle(Theme.fur).frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.mono(.callout, .bold))
                Text(text).font(Theme.mono(.caption)).foregroundStyle(.secondary)
            }
        }
    }
}
