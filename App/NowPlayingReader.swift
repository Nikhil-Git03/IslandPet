import Foundation
import MediaPlayer

/// Reads what the Apple Music app is playing, on-device, after you allow it.
/// Nothing is sent anywhere; only the title, artist and genre are kept, and
/// only in IslandPet's private storage.
@MainActor
enum NowPlayingReader {
    private static var observers: [NSObjectProtocol] = []

    static var authorized: Bool { MPMediaLibrary.authorizationStatus() == .authorized }
    static var notDetermined: Bool { MPMediaLibrary.authorizationStatus() == .notDetermined }

    static func requestAccess() async -> Bool {
        await withCheckedContinuation { cont in
            MPMediaLibrary.requestAuthorization { status in
                cont.resume(returning: status == .authorized)
            }
        }
    }

    static func read() -> NowPlaying? {
        guard authorized else { return nil }
        let player = MPMusicPlayerController.systemMusicPlayer
        guard let item = player.nowPlayingItem, let title = item.title, !title.isEmpty else { return nil }
        let position = player.currentPlaybackTime
        let elapsed = position.isFinite ? max(0, position) : 0
        return NowPlaying(title: clip(title, 40),
                          artist: clip(item.artist ?? "", 30),
                          genre: clip(item.genre ?? "", 24),
                          startedAt: Date().addingTimeInterval(-elapsed),
                          duration: item.playbackDuration.isFinite ? item.playbackDuration : 0,
                          isPlaying: player.playbackState == .playing)
    }

    /// While IslandPet is open, follow song changes instantly.
    static func startObserving(_ onChange: @escaping @MainActor () -> Void) {
        guard authorized, observers.isEmpty else { return }
        let player = MPMusicPlayerController.systemMusicPlayer
        player.beginGeneratingPlaybackNotifications()
        let center = NotificationCenter.default
        for name in [Notification.Name.MPMusicPlayerControllerNowPlayingItemDidChange,
                     .MPMusicPlayerControllerPlaybackStateDidChange] {
            observers.append(center.addObserver(forName: name, object: player, queue: .main) { _ in
                Task { @MainActor in onChange() }
            })
        }
    }

    private static func clip(_ s: String, _ n: Int) -> String {
        s.count > n ? String(s.prefix(n - 1)) + "…" : s
    }
}
