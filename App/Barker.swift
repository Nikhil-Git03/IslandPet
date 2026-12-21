import AVFoundation
import Foundation

/// Lost & found: makes the phone bark so you can find it.
/// The bark is synthesized in code (no audio files, no downloads) and plays
/// through the media channel, so it's heard even with the silent switch on.
@MainActor
enum Barker {
    private static var player: AVAudioPlayer?

    static func bark(rounds: Int = 4) async {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.duckOthers])
        try? session.setActive(true)

        guard let data = makeBarkWAV(rounds: rounds),
              let p = try? AVAudioPlayer(data: data) else { return }
        p.volume = 1.0
        player = p
        p.play()
        try? await Task.sleep(nanoseconds: UInt64((p.duration + 0.3) * 1_000_000_000))
        player = nil
        if MusicSync.isAwake {
            // Hand the session back to Live song sync without interrupting music.
            try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        } else {
            try? session.setActive(false, options: [.notifyOthersOnDeactivation])
        }
    }

    /// "Woof woof … woof woof …" as 16-bit mono PCM.
    private static func makeBarkWAV(rounds: Int) -> Data? {
        let rate = 22_050.0
        var samples: [Int16] = []

        func silence(_ seconds: Double) {
            samples.append(contentsOf: repeatElement(0, count: Int(seconds * rate)))
        }

        func woof(pitch: Double) {
            let length = 0.2
            let n = Int(length * rate)
            var phase = 0.0
            var noise: UInt32 = 0x1234_5678
            for i in 0..<n {
                let t = Double(i) / rate
                let progress = t / length
                let freq = pitch * (1.0 - 0.55 * progress)          // pitch drops: "wooo-f"
                phase += 2 * .pi * freq / rate
                noise = noise &* 1_664_525 &+ 1_013_904_223
                let white = Double(Int32(bitPattern: noise)) / Double(Int32.max)
                let attack = min(1.0, t / 0.012)
                let decay = exp(-progress * 3.2)
                let tone = 0.55 * sin(phase) + 0.25 * sin(2 * phase) + 0.12 * sin(3 * phase)
                let v = (tone + 0.22 * white * (1 - progress)) * attack * decay
                samples.append(Int16(max(-1, min(1, v)) * 30_000))
            }
        }

        for round in 0..<rounds {
            woof(pitch: 520)
            silence(0.1)
            woof(pitch: 470)
            silence(round == rounds - 1 ? 0.1 : 0.7)
        }

        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        let byteCount = samples.count * 2
        data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36 + byteCount))
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8)); append(UInt32(16))
        append(UInt16(1)); append(UInt16(1))                         // PCM, mono
        append(UInt32(rate)); append(UInt32(rate * 2))                // sample rate, byte rate
        append(UInt16(2)); append(UInt16(16))                         // block align, bits
        data.append(contentsOf: Array("data".utf8)); append(UInt32(byteCount))
        for s in samples { append(s) }
        return data
    }
}
