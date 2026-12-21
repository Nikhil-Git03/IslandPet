import SwiftUI

/// Pixel art for the dog. Every sprite is a list of rows; each character is a
/// palette key and "." is transparent. Colours are chosen to pop on the pure
/// black of the Dynamic Island: no dark outline, warm mid-tones, bright eyes.
enum PetSprites {
    static let palette: [Character: Color] = [
        "O": Color(hex: 0xEBAE5E), // golden fur
        "S": Color(hex: 0xB8743A), // fur shade / tail
        "D": Color(hex: 0xA8643A), // floppy ears
        "H": Color(hex: 0xFFDCA6), // fur highlight
        "N": Color(hex: 0xFF8FA8), // tongue / blush
        "W": Color(hex: 0xFFF3E0), // muzzle / belly / bone
        "E": Color(hex: 0xFFFFFF), // eye shine
        "P": Color(hex: 0x2A1A12), // eye
        "K": Color(hex: 0x3A2216), // nose / mouth / closed eyes
        "R": Color(hex: 0xFF5C8A), // heart
        "B": Color(hex: 0xA9B2FF), // zzz
    ]

    // 16 x 16. Rows 6...10 are the face and get swapped per mood.
    private static let head: [String] = [
        "....OOOOOOOO....",
        "..DOOOOOOOOOOD..",
        ".DDOHOOOOOOOODD.",
        "DDDOOOOOOOOOODDD",
        "DDDOOOOOOOOOODDD",
        "DDDOOOOOOOOOODDD",
    ]

    private static let body: [String] = [
        "...OOOOOOOOOO.S.",
        "..OOOWWWWWWOOOS.",
        ".OOOWWWWWWWWOOO.",
        ".OSOOWWWWWWOOSO.",
        "..WW.SSSSSS.WW..",
    ]

    private static let faces: [PetMood: [String]] = [
        .idle: [
            "DDOEPOOOOOOEPODD",
            "DDOPPOOOOOOPPODD",
            ".DOOOWWKKWWOOOD.",
            ".DOOOKWWWWKOOOD.",
            "..OOOOKKKKOOOO..",
        ],
        .sleepy: [
            "DDOOOOOOOOOOOODD",
            "DDOKKOOOOOOKKODD",
            ".DOOOWWKKWWOOOD.",
            ".DOOOWWWWWWOOOD.",
            "..OOOOWKKWOOOO..",
        ],
        .hungry: [
            "DDOEPOOOOOOEPODD",
            "DDOPPOOOOOOPPODD",
            ".DOOOWWKKWWOOOD.",
            ".DOOOWKKKKWOOOD.",
            "..OOOOWNNWOOOO..",
        ],
        .happy: [
            "DDOOKOOOOOOKOODD",
            "DDOKOKOOOOKOKODD",
            ".DNOOWWKKWWOOND.",
            ".DOOOKWWWWKOOOD.",
            "..OOOOKNNKOOOO..",
        ],
    ]

    static func dog(_ mood: PetMood) -> [String] {
        head + (faces[mood] ?? faces[.idle]!) + body
    }

    static let heart: [String] = [
        ".RR.RR.",
        "RRRRRRR",
        "RRRRRRR",
        ".RRRRR.",
        "..RRR..",
        "...R...",
    ]

    static let zzz: [String] = [
        "....BBB",
        ".....B.",
        "....BBB",
        "BBBB...",
        "..B....",
        ".B.....",
        "BBBB...",
    ]

    static let bone: [String] = [
        "WW....WW",
        "WWWWWWWW",
        "WWWWWWWW",
        "WW....WW",
    ]

    static func accessory(_ mood: PetMood) -> [String]? {
        switch mood {
        case .idle: return nil
        case .sleepy: return zzz
        case .hungry: return bone
        case .happy: return heart
        }
    }
}

/// Draws a sprite crisply at any size: one filled path per colour, every
/// pixel snapped to the same grid, so there are no seams or blur.
struct PixelArtView: View {
    let rows: [String]
    var palette: [Character: Color] = PetSprites.palette

    private var width: Int { rows.map(\.count).max() ?? 1 }
    private var keys: [Character] {
        Array(Set(rows.joined())).filter { $0 != "." }.sorted()
    }

    var body: some View {
        ZStack {
            ForEach(keys, id: \.self) { key in
                PixelLayer(rows: rows, key: key, columns: width)
                    .fill(palette[key] ?? .white)
            }
        }
        .aspectRatio(CGFloat(width) / CGFloat(max(rows.count, 1)), contentMode: .fit)
    }
}

private struct PixelLayer: Shape {
    let rows: [String]
    let key: Character
    let columns: Int

    func path(in rect: CGRect) -> Path {
        let cell = min(rect.width / CGFloat(columns), rect.height / CGFloat(rows.count))
        let originX = rect.minX + (rect.width - cell * CGFloat(columns)) / 2
        let originY = rect.minY + (rect.height - cell * CGFloat(rows.count)) / 2
        var path = Path()
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() where ch == key {
                path.addRect(CGRect(x: originX + CGFloat(x) * cell,
                                    y: originY + CGFloat(y) * cell,
                                    width: cell, height: cell))
            }
        }
        return path
    }
}

/// The dog plus its mood accessory (heart / zzz / bone) floating top-right.
struct PetSpriteView: View {
    let mood: PetMood
    var showAccessory = true

    var body: some View {
        PixelArtView(rows: PetSprites.dog(mood))
            .overlay(alignment: .topTrailing) {
                if showAccessory, let acc = PetSprites.accessory(mood) {
                    GeometryReader { geo in
                        PixelArtView(rows: acc)
                            .frame(width: geo.size.width * 0.4, height: geo.size.height * 0.4)
                            .offset(x: geo.size.width * 0.72, y: -geo.size.height * 0.12)
                    }
                }
            }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
