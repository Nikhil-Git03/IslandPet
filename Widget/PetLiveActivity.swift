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

private let fur = Color(hex: 0xEBAE5E)
private let pink = Color(hex: 0xFF5C8A)

struct PetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PetAttributes.self) { context in
            LockScreenPetView(pet: context.state.pet)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let pet = context.state.pet
            // Pose is worked out at render time; the stale date makes the
            // system re-render when it is due to change.
            let now = Date()
            let pose = pet.pose(at: now)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    PetSpriteView(pose: pose)
                        .frame(width: 50, height: 62)
                        .padding(.leading, 6)
                        .padding(.top, 2)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(pet.name)
                            .font(.system(.headline, design: .monospaced))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(pose.label)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(fur)
                            .lineLimit(1)
                        if let away = pet.awaySince {
                            Text(timerInterval: away...away.addingTimeInterval(7 * 86400), countsDown: false)
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                    .padding(.trailing, 6)
                    .padding(.top, 6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 7) {
                        ThoughtLine(text: pet.thought)
                        if pet.isAskingMood(at: now) {
                            MoodRow()
                        } else if let song = pet.song(at: now) {
                            SongRow(song: song)
                        } else {
                            HungerBar(pet: pet)
                        }
                        CareButtons()
                    }
                    .padding(.horizontal, 6)
                }
            } compactLeading: {
                PetSpriteView(pose: pose, showAccessory: false)
                    .frame(width: 20, height: 24)
            } compactTrailing: {
                CompactStatus(pet: pet, pose: pose)
            } minimal: {
                PetSpriteView(pose: pose, showAccessory: false)
                    .frame(width: 18, height: 22)
            }
            .keylineTint(fur)
        }
    }
}

struct ThoughtLine: View {
    let text: String

    var body: some View {
        if !text.isEmpty {
            Text("💭 \(text)")
                .font(.system(.caption, design: .monospaced))
                .italic()
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .privacySensitive()
        }
    }
}

struct CareButtons: View {
    var body: some View {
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
}

/// "How was today?" — shown from 6 PM until answered.
struct MoodRow: View {
    var body: some View {
        HStack(spacing: 8) {
            Text("How was today?")
                .font(.system(.caption, design: .monospaced).weight(.bold))
                .foregroundStyle(.white)
            Spacer(minLength: 0)
            ForEach(DayMood.allCases, id: \.self) { mood in
                Button(intent: LogMoodIntent(mood: mood)) {
                    Text(mood.emoji).font(.title3)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// "♪ Title · Artist" with a progress bar that runs live through the song.
struct SongRow: View {
    let song: NowPlaying

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("♪ \(song.title)\(song.artist.isEmpty ? "" : " · \(song.artist)")")
                .font(.system(.caption, design: .monospaced).weight(.semibold))
                .foregroundStyle(Color(hex: 0x4FC3F7))
                .lineLimit(1)
                .privacySensitive()
            if song.duration > 0 {
                ProgressView(timerInterval: song.startedAt...song.endsAt, countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .tint(Color(hex: 0x4FC3F7))
            }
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
    let pose: PetPose

    var body: some View {
        if let until = pet.sleepTimerUntil, until > Date(), pose.label == "Bedtime tunes" {
            // Bedtime music countdown.
            Text(timerInterval: Date()...until, countsDown: true)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(Color(hex: 0x4FC3F7))
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 46)
        } else if let song = pet.song(at: Date()), song.duration > 0, pose.hat == .headphones {
            // Song progress ring.
            ProgressView(timerInterval: song.startedAt...song.endsAt, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.circular)
            .tint(Color(hex: 0x4FC3F7))
            .frame(width: 18, height: 18)
        } else if let since = pet.musicSince, pose.hat == .headphones {
            // How long you've been listening.
            Text(timerInterval: since...since.addingTimeInterval(86400), countsDown: false)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(Color(hex: 0x4FC3F7))
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 46)
        } else if let away = pet.awaySince, pose.accessory == .house {
            // Counts up how long you've been gone.
            Text(timerInterval: away...away.addingTimeInterval(7 * 86400), countsDown: false)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(fur)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 52)
        } else if let bubble = pose.bubble {
            Text(bubble)
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .foregroundStyle(fur)
        } else if let acc = pose.accessory {
            PixelArtView(rows: PetSprites.sprite(acc))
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
        let now = Date()
        let pose = pet.pose(at: now)
        HStack(alignment: .top, spacing: 14) {
            PetSpriteView(pose: pose)
                .frame(width: 52, height: 65)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(pet.name).font(.system(.headline, design: .monospaced))
                    Spacer()
                    if let away = pet.awaySince {
                        Text(timerInterval: away...away.addingTimeInterval(7 * 86400), countsDown: false)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(fur)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 70)
                    } else {
                        Text(pose.label)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(fur)
                    }
                }
                ThoughtLine(text: pet.thought)
                if pet.isAskingMood(at: now) {
                    MoodRow()
                } else if let song = pet.song(at: now) {
                    SongRow(song: song)
                } else {
                    HungerBar(pet: pet)
                }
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
