import SwiftUI

/// A 1080 x 1920 pixel-art card of the dog, sized for an Instagram story.
/// Made entirely on the phone; it only leaves when *you* share it.
struct PostcardView: View {
    let pet: PetState
    let line: String
    let streak: Int
    let now: Date

    var body: some View {
        let pose = pet.pose(at: now)
        VStack(spacing: 16) {
            Text("ISLANDPET")
                .font(.system(size: 14, weight: .black, design: .monospaced))
                .tracking(6)
                .foregroundStyle(Theme.fur)
                .padding(.top, 40)
            Spacer()
            PetSpriteView(pose: pose)
                .frame(width: 220, height: 275)
            Text(pet.name)
                .font(.system(size: 34, weight: .heavy, design: .monospaced))
                .foregroundStyle(.white)
            Text(pose.label.uppercased())
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .tracking(3)
                .foregroundStyle(Theme.fur)
            if !line.isEmpty {
                Text("“\(line)”")
                    .font(.system(size: 15, design: .monospaced))
                    .italic()
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.08)))
                    .padding(.horizontal, 28)
            }
            HStack(spacing: 10) {
                chip("AGE", pet.ageText(at: now))
                chip("FED", "\(pet.timesFed)")
                chip("PLAYED", "\(pet.timesPlayed)")
                chip("☀️ STREAK", "\(streak)")
            }
            .padding(.horizontal, 20)
            Spacer()
            Text("a pixel pet living in my Dynamic Island")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.white.opacity(0.5))
                .padding(.bottom, 36)
        }
        .frame(width: 360, height: 640)
        .background(Color.black)
    }

    private func chip(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundStyle(.white.opacity(0.6))
            Text(value).font(.system(size: 13, weight: .bold, design: .monospaced)).foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.08)))
    }
}

enum Postcard {
    @MainActor
    static func render(pet: PetState, line: String, streak: Int) -> UIImage? {
        let renderer = ImageRenderer(content: PostcardView(pet: pet, line: line, streak: streak, now: .now))
        renderer.scale = 3   // 360x640 pt → 1080x1920 px
        return renderer.uiImage
    }
}

struct PostcardSheet: View {
    let image: UIImage

    var body: some View {
        VStack(spacing: 16) {
            Image(uiImage: image)
                .resizable()
                .interpolation(.none)
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 30)
            ShareLink(item: Image(uiImage: image),
                      preview: SharePreview("IslandPet postcard", image: Image(uiImage: image))) {
                Label("Share", systemImage: "square.and.arrow.up")
                    .font(Theme.mono(.headline, .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.fur)
            .padding(.horizontal, 30)
        }
        .padding(.vertical, 24)
        .presentationDetents([.large])
        .preferredColorScheme(.dark)
    }
}
