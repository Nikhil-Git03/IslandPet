import AVFoundation
import Foundation
import MediaPlayer

/// "Live song sync" (opt-in): keeps IslandPet awake in the background *only
/// while Apple Music is playing*, so the island follows every skip — even
/// from the Lock Screen or Control Center.
///
/// How: it plays silence mixed with other audio (never pauses or ducks
/// Apple Music), which lets iOS keep the app running. It watches Apple
/// Music for changes, updates the Live Activity when the song or play state
/// changes, and goes back to sleep 2 minutes after the music stops.
@MainActor
enum MusicSync {
    static let enabledKey = "liveSongSync"
    /// Off while Battery saver or Low Power Mode is on.
    static var enabled: Bool { UserDefaults.standard.bool(forKey: enabledKey) && !PowerSaver.on }
    static var isAwake: Bool { engine != nil }

    /// Called after every update so the app screen can refresh.
    static var onUpdate: ((PetState) -> Void)?

    private static var engine: AVAudioEngine?
    private static var pollTask: Task<Void, Never>?
    private static var pausedSince: Date?
    private static var lastKey = ""

    static func setEnabled(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: enabledKey)
        if on { start() } else { stop() }
    }

    /// Start watching Apple Music (safe to call often).
    static func start() {
        watchPowerMode()
        guard NowPlayingReader.authorized else { return }
        NowPlayingReader.startObserving { check() }
        check()
        guard enabled, pollTask == nil else { return }
        // Song changes arrive as notifications; this slow poll is only a
        // backup for a missed one, and stops when sync turns off.
        pollTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                if !enabled { stop(); return }
                if isAwake { check() }
            }
        }
    }

    private static var powerObserver: NSObjectProtocol?

    /// Low Power Mode on → stop following live; off → pick it back up.
    private static func watchPowerMode() {
        guard powerObserver == nil else { return }
        powerObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { _ in
            Task { @MainActor in
                if enabled { start() } else { stop() }
            }
        }
    }

    static func stop() {
        pollTask?.cancel()
        pollTask = nil
        keepAwake(false)
    }

    /// Looks at Apple Music and updates the island if anything changed.
    static func check() {
        let np = NowPlayingReader.read()
        let playing = np?.isPlaying ?? false

        if !enabled, isAwake { keepAwake(false) }   // Battery saver / Low Power Mode turned on
        if enabled {
            if playing {
                pausedSince = nil
                keepAwake(true)
            } else if isAwake {
                if pausedSince == nil { pausedSince = Date() }
                if let since = pausedSince, Date().timeIntervalSince(since) > 30 { keepAwake(false) }
            }
        }

        let key = "\(np?.title ?? "")|\(np?.artist ?? "")|\(playing)"
        guard key != lastKey else { return }
        lastKey = key
        Task { @MainActor in
            let pet = await PetEngine.apply(spontaneous: false) { pet, now in pet.settled(at: now) }
            onUpdate?(pet)
        }
    }

    private static func keepAwake(_ on: Bool) {
        if on {
            guard engine == nil else { return }
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try? session.setActive(true)

            let e = AVAudioEngine()
            let node = AVAudioPlayerNode()
            e.attach(node)
            let format = e.mainMixerNode.outputFormat(forBus: 0)
            e.connect(node, to: e.mainMixerNode, format: format)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(format.sampleRate)) else { return }
            buffer.frameLength = buffer.frameCapacity          // one second of silence (zeros)
            e.mainMixerNode.outputVolume = 0
            do {
                try e.start()
                node.scheduleBuffer(buffer, at: nil, options: .loops)
                node.play()
                engine = e
            } catch {
                engine = nil
            }
        } else {
            engine?.stop()
            engine = nil
            pausedSince = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        }
    }
}
