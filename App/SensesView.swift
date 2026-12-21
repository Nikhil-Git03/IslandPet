import SwiftUI

/// The dog's "senses" are Shortcuts automations that quietly run one of
/// IslandPet's actions. Nothing is tracked by the app itself: you choose
/// exactly which events it hears about, and you can delete them any time.
struct Sense: Identifiable {
    let id: PetEventKind
    let icon: String
    let title: String
    let effect: String
    let trigger: String
    let action: String
    var tip: String? = nil
}

let senses: [Sense] = [
    Sense(id: .leftHome, icon: "door.left.hand.open", title: "Waits at the door",
          effect: "When you leave, the dog sits by the door and the island counts how long you've been gone.",
          trigger: "Leave › choose Home", action: "Pet Sense: Left Home"),
    Sense(id: .arrivedHome, icon: "house.fill", title: "Welcome home",
          effect: "When you get back, it goes wild with hearts.",
          trigger: "Arrive › choose Home", action: "Pet Sense: Arrived Home"),
    Sense(id: .wokeUp, icon: "alarm.fill", title: "Wakes up with you",
          effect: "Stop your alarm and the dog wakes up too, greets you and keeps a morning streak.",
          trigger: "Alarm › Is Stopped › Wake-Up or Any", action: "Pet Sense: Woke Up"),
    Sense(id: .chargerOn, icon: "bolt.fill", title: "Charger nap",
          effect: "Plug in and it curls up for a nap. Also helps it guess how long you slept.",
          trigger: "Charger › Is Connected", action: "Pet Sense: Charger Connected"),
    Sense(id: .chargerOff, icon: "bolt.slash.fill", title: "Nap's over",
          effect: "Unplug and it wakes from its nap.",
          trigger: "Charger › Is Disconnected", action: "Pet Sense: Charger Disconnected"),
    Sense(id: .batteryLow, icon: "battery.25", title: "Low-battery panic",
          effect: "Below 20% it panics and waves at you until you charge.",
          trigger: "Battery Level › Falls Below 20%", action: "Pet Sense: Battery Low"),
    Sense(id: .musicOn, icon: "headphones", title: "Music Buddy",
          effect: "Open your music app and the dog puts on headphones, bobs along and times your session.",
          trigger: "App › choose Spotify / Music / YT Music › Is Opened", action: "Pet Sense: Music Started",
          tip: "It reacts to the app opening, not the song: iOS doesn't let it see what's playing."),
    Sense(id: .musicOff, icon: "headphones.slash", title: "Music Buddy (end)",
          effect: "Leave the music app and it keeps the headphones on 20 more minutes, then logs your music time.",
          trigger: "App › same music app › Is Closed", action: "Pet Sense: Music Stopped"),
    Sense(id: .sleepTimer, icon: "moon.zzz.fill", title: "Bedtime music timer",
          effect: "The dog yawns in its headphones and counts down in the island while you fall asleep to music.",
          trigger: "Time of Day › your bedtime (or just say \"Hey Siri, bedtime music\")", action: "Start Bedtime Music Timer",
          tip: "In the same automation, add a \"Wait\" action (same minutes) and then a \"Pause\" action. Shortcuts stops your music, not IslandPet."),
]

struct SensesView: View {
    @ObservedObject var model: PetViewModel
    @State private var expanded: PetEventKind?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Senses")
                    .font(Theme.mono(.largeTitle, .heavy))
                Text("Teach \(model.pet.name) to notice your day using Shortcuts automations. Each takes about 30 seconds to set up, runs only on your phone, and you can remove it any time in the Shortcuts app.")
                    .font(Theme.mono(.footnote))
                    .foregroundStyle(.secondary)

                ForEach(senses) { sense in
                    senseCard(sense)
                }

                Card("Privacy") {
                    Text("IslandPet never tracks location, apps or battery by itself. It only hears about an event when *your* automation tells it, and it keeps that note on this phone.")
                        .font(Theme.mono(.caption))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)
        }
        .background(Color.black.ignoresSafeArea())
        .foregroundStyle(.white)
    }

    private func senseCard(_ s: Sense) -> some View {
        let last = model.events.last { $0.kind == s.id }
        return Card {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: s.icon)
                    .font(.title2)
                    .foregroundStyle(Theme.fur)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 4) {
                    Text(s.title).font(Theme.mono(.headline, .bold))
                    Text(s.effect).font(Theme.mono(.caption)).foregroundStyle(.secondary)
                    Text(last.map { "Last sensed \($0.at.formatted(.relative(presentation: .named)))" } ?? "Not set up yet")
                        .font(Theme.mono(.caption2))
                        .foregroundStyle(last == nil ? Theme.pink : .green)
                }
            }
            if expanded == s.id {
                VStack(alignment: .leading, spacing: 6) {
                    step(1, "Open the Shortcuts app › Automation tab › +")
                    step(2, "Pick: \(s.trigger)")
                    step(3, "Choose \"Run Immediately\", turn off \"Notify When Run\", tap Next")
                    step(4, "Tap \"New Blank Automation\" › Add Action")
                    step(5, "Search \"IslandPet\" and pick \"\(s.action)\". Done!")
                    if let tip = s.tip {
                        Text("💡 \(tip)").font(Theme.mono(.caption2)).foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 4)
            }
            HStack {
                Button(expanded == s.id ? "Hide steps" : "How to set up") {
                    withAnimation { expanded = expanded == s.id ? nil : s.id }
                }
                Spacer()
                Button("Try it") { model.simulate(s.id) }
            }
            .font(Theme.mono(.caption, .bold))
            .buttonStyle(.bordered)
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("\(n)").font(Theme.mono(.caption, .bold)).foregroundStyle(Theme.fur)
            Text(text).font(Theme.mono(.caption))
        }
    }
}
