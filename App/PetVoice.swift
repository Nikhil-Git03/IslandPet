import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Optional "voice" for the dog using Apple Intelligence's on-device model
/// (iOS 26+, Apple Intelligence turned on). Everything runs on the phone:
/// no internet, no accounts, no data leaves the device.
///
/// Guard rails:
/// - It only ever *phrases* text. Decisions stay with PetBrain's fixed rules.
/// - Its only input is the dog's own state and the diary facts.
/// - Output is trimmed to one short line and checked; anything odd (links,
///   handles, overly long text) is thrown away and the built-in line is used.
enum PetVoice {
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability { return true }
        }
        #endif
        return false
    }

    private static let persona = """
    You are the inner voice of a tiny, cheerful pixel-art dog that lives in an \
    iPhone's Dynamic Island. Speak in first person as the dog: warm, playful, \
    simple words. Never mention being an AI, a model, or a phone app. Never \
    ask for personal information. Never include links, usernames, or numbers \
    that were not given to you. Never give advice about health, money, or \
    safety. Keep it kind.
    """

    static func thought(for pet: PetState, at now: Date) async -> String? {
        let prompt = """
        The dog's name is \(pet.name). Right now it feels: \(pet.pose(at: now).label). \
        What it wants: \(pet.want.label.lowercased()). \
        Write ONE short thought the dog is having, at most 10 words. Reply with the thought only.
        """
        return await ask(prompt, maxChars: 70)
    }

    static func diary(name: String, facts: [String]) async -> String? {
        guard !facts.isEmpty else { return nil }
        let prompt = """
        The dog's name is \(name). Facts about today:
        \(facts.map { "- \($0)" }.joined(separator: "\n"))
        Write the dog's diary entry about today in 2 or 3 short sentences, \
        using only these facts. Reply with the entry only.
        """
        return await ask(prompt, maxChars: 320)
    }

    private static func ask(_ prompt: String, maxChars: Int) async -> String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), isAvailable {
            let session = LanguageModelSession(instructions: persona)
            guard let reply = try? await session.respond(to: prompt) else { return nil }
            return sanitize(reply.content, maxChars: maxChars)
        }
        #endif
        return nil
    }

    static func sanitize(_ raw: String, maxChars: Int) -> String? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        text = text.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”'"))
        if maxChars < 100, let first = text.split(whereSeparator: \.isNewline).first {
            text = String(first)
        }
        let lower = text.lowercased()
        let banned = ["http", "www.", ".com", "@", "ai model", "language model", "as an ai"]
        guard !text.isEmpty, text.count <= maxChars, !banned.contains(where: lower.contains) else { return nil }
        return text
    }
}
