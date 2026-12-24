import AppIntents
import BackgroundTasks
import SwiftUI

let refreshTaskID = "com.islandpet.refresh"

@main
struct IslandPetApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Only the app (not the widget) reads Apple Music. Intents run in the
        // app's process, so they get the song too.
        PetEngine.nowPlayingProvider = { NowPlayingReader.read() }
        PetEngine.barkHandler = { await Barker.bark() }
        PetEngine.batteryProvider = { BatteryReader.read() }
        // Create the geofence listener at launch so iOS can deliver
        // leave/arrive events even when it relaunches us in the background.
        _ = HomeSensor.shared
        // If the Music Started automation launched us in the background, start
        // following Apple Music right away (when Live song sync is on).
        Task { @MainActor in MusicSync.start() }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { scheduleRefresh() }
        }
        // Best-effort: iOS decides when (or whether) this runs. It just keeps
        // the island's mood fresh; hunger itself animates without it.
        .backgroundTask(.appRefresh(refreshTaskID)) {
            await PetEngine.refresh()
            await MainActor.run { scheduleRefresh() }
        }
    }
}

func scheduleRefresh() {
    let request = BGAppRefreshTaskRequest(identifier: refreshTaskID)
    // Hourly is plenty (hunger animates on its own); every 3 h in Battery saver.
    request.earliestBeginDate = Date(timeIntervalSinceNow: PowerSaver.on ? 3 * 3600 : 3600)
    try? BGTaskScheduler.shared.submit(request)
}

/// "Hey Siri, summon IslandPet" — and usable in Shortcuts automations.
struct IslandPetShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: SummonPetIntent(),
                    phrases: ["Summon \(.applicationName)", "Bring back \(.applicationName)"],
                    shortTitle: "Summon Pet",
                    systemImageName: "pawprint.fill")
        AppShortcut(intent: FeedPetIntent(),
                    phrases: ["Feed \(.applicationName)"],
                    shortTitle: "Feed Pet",
                    systemImageName: "fork.knife")
        AppShortcut(intent: DoTrickIntent(),
                    phrases: ["Tell \(.applicationName) to \(\.$trick)",
                              "Ask \(.applicationName) to \(\.$trick)",
                              "\(.applicationName) \(\.$trick)"],
                    shortTitle: "Do a Trick",
                    systemImageName: "star.fill")
        AppShortcut(intent: FindPhoneIntent(),
                    phrases: ["Where's \(.applicationName)", "Where is \(.applicationName)",
                              "Find \(.applicationName)", "\(.applicationName) bark"],
                    shortTitle: "Find My Phone",
                    systemImageName: "speaker.wave.3.fill")
        AppShortcut(intent: MusicSleepTimerIntent(),
                    phrases: ["\(.applicationName) bedtime music", "Start \(.applicationName) sleep timer"],
                    shortTitle: "Bedtime Music",
                    systemImageName: "moon.zzz.fill")
        AppShortcut(intent: PlayPetIntent(),
                    phrases: ["Play with \(.applicationName)"],
                    shortTitle: "Play",
                    systemImageName: "tennisball.fill")
    }
}
