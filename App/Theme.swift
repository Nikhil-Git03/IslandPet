import SwiftUI

enum Theme {
    static let fur = Color(hex: 0xEBAE5E)
    static let pink = Color(hex: 0xFF5C8A)
    static let card = Color.white.opacity(0.06)

    static func mono(_ style: Font.TextStyle, _ weight: Font.Weight = .regular) -> Font {
        .system(style, design: .monospaced).weight(weight)
    }
}

struct Card<Content: View>: View {
    let title: String?
    @ViewBuilder var content: Content

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Text(title.uppercased())
                    .font(Theme.mono(.caption, .bold))
                    .foregroundStyle(Theme.fur)
                    .tracking(2)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
    }
}

struct StatBar: View {
    let label: String
    let value: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                Spacer()
                Text("\(Int(value.rounded()))")
            }
            .font(Theme.mono(.caption, .bold))
            .foregroundStyle(.secondary)
            // Chunky pixel-style bar: 20 segments.
            HStack(spacing: 2) {
                ForEach(0..<20, id: \.self) { i in
                    Rectangle()
                        .fill(Double(i) < value / 5 ? color : Color.white.opacity(0.08))
                }
            }
            .frame(height: 10)
        }
    }
}

struct StatChip: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(title).font(Theme.mono(.caption2)).foregroundStyle(.secondary)
            Text(value).font(Theme.mono(.callout, .bold)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card))
    }
}
