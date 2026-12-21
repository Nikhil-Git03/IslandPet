import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct IslandPetWidgetBundle: WidgetBundle {
    var body: some Widget {
        PetLiveActivity()
    }
}

private let fur = Color(hex: 0xF5A142)
private let pink = Color(hex: 0xFF5C8A)

struct PetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PetAttributes.self) { context in
            LockScreenPetView(pet: context.state.pet)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let pet = context.state.pet
            // Mood is worked out at render time; the stale date makes the
            // system re-render when the mood is due to change.
            let mood = pet.mood(at: .now)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    PetSpriteView(mood: mood)
                        .frame(width: 52, height: 52)
                        .padding(.leading, 6)
                        .padding(.top, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(pet.name)
                            .font(.system(.headline, design: .monospaced))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(mood.label)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(fur)
                    }
                    .padding(.trailing, 6)
                    .padding(.top, 6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        HungerBar(pet: pet)
                        HStack(spacing: 10) {
                            Button(intent: FeedPetIntent()) {
                                Label("Feed", systemImage: "fork.knife")
                                    .frame(maxWidth: .infinity)
                            }
                            .tint(fur)
                            Button(intent: PlayPetIntent()) {
                                Label("Play", systemImage: "tennisball.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .tint(pink)
                        }
                        .buttonStyle(.borderedProminent)
                        .font(.system(.subheadline, design: .monospaced).weight(.bold))
                    }
                    .padding(.horizontal, 6)
                }
            } compactLeading: {
                PetSpriteView(mood: mood, showAccessory: false)
                    .frame(width: 22, height: 22)
            } compactTrailing: {
                CompactStatus(pet: pet, mood: mood)
            } minimal: {
                PetSpriteView(mood: mood, showAccessory: false)
                    .frame(width: 20, height: 20)
            }
            .keylineTint(fur)
        }
    }
}

/// Fills up live as the pet gets hungrier (no updates needed).
struct HungerBar: View {
    let pet: PetState

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "fork.knife")
                .font(.caption2)
                .foregroundStyle(.secondary)
            ProgressView(timerInterval: pet.hungerTimerRange, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(fur)
        }
    }
}

struct CompactStatus: View {
    let pet: PetState
    let mood: PetMood

    var body: some View {
        if let acc = PetSprites.accessory(mood) {
            PixelArtView(rows: acc)
                .frame(width: 16, height: 16)
        } else {
            ProgressView(timerInterval: pet.hungerTimerRange, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.circular)
            .tint(fur)
            .frame(width: 18, height: 18)
        }
    }
}

struct LockScreenPetView: View {
    let pet: PetState

    var body: some View {
        let mood = pet.mood(at: .now)
        HStack(spacing: 14) {
            PetSpriteView(mood: mood)
                .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(pet.name).font(.system(.headline, design: .monospaced))
                    Spacer()
                    Text(mood.label)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(fur)
                }
                HungerBar(pet: pet)
                HStack(spacing: 8) {
                    Button(intent: FeedPetIntent()) {
                        Label("Feed", systemImage: "fork.knife")
                    }
                    .tint(fur)
                    Button(intent: PlayPetIntent()) {
                        Label("Play", systemImage: "tennisball.fill")
                    }
                    .tint(pink)
                }
                .buttonStyle(.borderedProminent)
                .font(.system(.caption, design: .monospaced).weight(.bold))
            }
        }
        .foregroundStyle(.white)
        .padding(14)
    }
}
