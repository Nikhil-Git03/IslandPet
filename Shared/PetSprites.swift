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
        "X": Color(hex: 0xE53935), // santa red / roof
        "Y": Color(hex: 0xFFD54A), // yellow: stars, flame, bolt
        "C": Color(hex: 0x4FC3F7), // cyan: party hat, fireworks
        "L": Color(hex: 0xD2783C), // terracotta: diya, door
        "G": Color(hex: 0x9E9E9E), // grey: battery
        "Z": Color(hex: 0xFF8A3D), // orange flame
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

    /// Height of the space above the head reserved for hats.
    static let hatRows = 4

    /// 16 x 20 canvas: 4 rows of headroom + the 16 x 16 dog, with an optional
    /// hat painted over the top. Always the same size, so nothing jumps.
    static func dog(_ mood: PetMood, hat: Hat?, season: Season? = nil) -> [String] {
        let blank = String(repeating: ".", count: 16)
        var rows = Array(repeating: blank, count: hatRows) + dog(mood)
        if let season {
            for (i, row) in coat(season).enumerated() where i < rows.count {
                rows[i] = overlay(row, onto: rows[i])
            }
        }
        if let hat {
            for (i, row) in hatSprite(hat).enumerated() where i < rows.count {
                rows[i] = overlay(row, onto: rows[i])
            }
        }
        return rows
    }

    private static func overlay(_ top: String, onto base: String) -> String {
        String(zip(top, base).map { t, b in t == "." ? b : t })
    }

    static func hatSprite(_ hat: Hat) -> [String] {
        switch hat {
        case .santa: return santaHat
        case .party: return partyHat
        case .headphones: return headphones
        }
    }

    // MARK: Seasonal coats (full 16 x 20 overlays; "." keeps the dog)

    static func coat(_ season: Season) -> [String] {
        switch season {
        case .winter: return winterCoat
        case .spring: return springCoat
        case .summer: return []
        case .monsoon: return monsoonCoat
        case .autumn: return autumnCoat
        }
    }

    /// Fur colours shift with the seasons: paler and fluffier in winter,
    /// sun-kissed in summer, richer in autumn.
    static func palette(for season: Season) -> [Character: Color] {
        var p = palette
        switch season {
        case .winter:
            p["O"] = Color(hex: 0xF2C384); p["H"] = Color(hex: 0xFFE9C4); p["S"] = Color(hex: 0xC98B4E)
        case .summer:
            p["O"] = Color(hex: 0xE89A3C); p["H"] = Color(hex: 0xFFD28A); p["S"] = Color(hex: 0xAE6528)
        case .autumn:
            p["O"] = Color(hex: 0xE0A252); p["D"] = Color(hex: 0x96532E)
        case .spring, .monsoon:
            break
        }
        return p
    }

    // Cosy scarf + fluffy cheek tufts.
    static let winterCoat: [String] = [
        "................", "................", "................", "................",
        "................", "................", "................", "................",
        "................", "................", "................", "................",
        "H..............H",
        "H..............H",
        "................",
        "...XXWXXWXXWX...",
        "..........XX....",
        "..........WX....",
        "................",
        "................",
    ]

    // A little flower tucked by the left ear.
    static let springCoat: [String] = [
        "................", "................", "................",
        "..N.............",
        ".NYN............",
        "..N.............",
    ]

    // Yellow raincoat over the shoulders and sides.
    static let monsoonCoat: [String] = [
        "................", "................", "................", "................",
        "................", "................", "................", "................",
        "................", "................", "................", "................",
        "................", "................", "................",
        "...YYYYYYYYYY...",
        "..YYY......YYY..",
        ".YYY........YYY.",
        ".YYY........YYY.",
        "................",
    ]

    // A falling leaf landed on its head.
    static let autumnCoat: [String] = [
        "................", "................",
        "..........Z.....",
        ".........ZZL....",
        "........ZZ......",
    ]

    // Covers rows 0...9: band over the head, cups over the floppy ears.
    static let headphones: [String] = [
        "................",
        "................",
        ".....GGGGGG.....",
        "...GG......GG...",
        "..G..........G..",
        "..G..........G..",
        ".CC..........CC.",
        "CCC..........CCC",
        "CCC..........CCC",
        ".CC..........CC.",
    ]

    static let note: [String] = [
        ".CCC",
        ".C.C",
        ".C..",
        ".C..",
        "CC..",
        "CC..",
    ]

    // Hats cover rows 0...4 (row 4 is the top of the head).
    static let santaHat: [String] = [
        "...........WW...",
        ".......XXXXWW...",
        ".....XXXXXXX....",
        "....XXXXXXXXX...",
        "...WWWWWWWWWW...",
    ]

    static let partyHat: [String] = [
        ".......Y........",
        ".......C........",
        "......CYC.......",
        ".....YCYCY......",
        "....CYCYCYC.....",
    ]

    static func sprite(_ accessory: Accessory) -> [String] {
        switch accessory {
        case .heart: return heart
        case .zzz: return zzz
        case .bone: return bone
        case .bolt: return bolt
        case .battery: return battery
        case .house: return house
        case .sun: return sun
        case .paw: return paw
        case .star: return star
        case .diya: return diya
        case .fireworks: return fireworks
        case .note: return note
        }
    }

    static let bolt: [String] = [
        "..YY",
        ".YY.",
        "YYYY",
        ".YY.",
        "YY..",
    ]

    static let battery: [String] = [
        "GGGGGGG.",
        "GX....GG",
        "GX....GG",
        "GGGGGGG.",
    ]

    static let house: [String] = [
        "...X...",
        "..XXX..",
        ".XXXXX.",
        "XXXXXXX",
        ".WWLWW.",
        ".WWLWW.",
    ]

    static let sun: [String] = [
        "Y..Y..Y",
        ".YYYYY.",
        ".YYYYY.",
        "YYYYYYY",
        ".YYYYY.",
        ".YYYYY.",
        "Y..Y..Y",
    ]

    static let paw: [String] = [
        "N.N.N",
        ".....",
        ".NNN.",
        "NNNNN",
        ".NNN.",
    ]

    static let star: [String] = [
        "..Y..",
        ".YYY.",
        "YYYYY",
        ".YYY.",
        ".Y.Y.",
    ]

    static let diya: [String] = [
        "...Y...",
        "..YZY..",
        "...Z...",
        "LLLLLLL",
        ".LLLLL.",
        "..LLL..",
    ]

    static let fireworks: [String] = [
        "Y..C..Y",
        ".Y.C.Y.",
        "..YXY..",
        "CCCXCCC",
        "..YXY..",
        ".Y.C.Y.",
        "Y..C..Y",
    ]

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

/// The dog in a pose: face, hat, trick rotation, plus its accessory (heart,
/// zzz, bone, bolt, house…) floating top-right and an optional speech bubble.
struct PetSpriteView: View {
    let pose: PetPose
    var showAccessory = true

    init(pose: PetPose, showAccessory: Bool = true) {
        self.pose = pose
        self.showAccessory = showAccessory
    }

    init(mood: PetMood, showAccessory: Bool = true) {
        self.pose = PetPose(face: mood, hat: nil, accessory: PetState.accessory(for: mood), label: mood.label)
        self.showAccessory = showAccessory
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .topLeading) {
                PixelArtView(rows: PetSprites.dog(pose.face, hat: pose.hat, season: pose.season),
                             palette: PetSprites.palette(for: pose.season))
                    .scaleEffect(x: pose.flipped ? -1 : 1, y: 1)
                    .rotationEffect(.degrees(pose.rotation))
                    .frame(width: w, height: h)
                if showAccessory, let acc = pose.accessory {
                    PixelArtView(rows: PetSprites.sprite(acc))
                        .frame(width: w * 0.36, height: h * 0.3)
                        .offset(x: w * 0.74, y: -h * 0.04)
                }
                if showAccessory, let bubble = pose.bubble {
                    Text(bubble)
                        .font(.system(size: max(8, w * 0.16), weight: .black, design: .monospaced))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 3)
                        .background(RoundedRectangle(cornerRadius: 3).fill(Color.white))
                        .fixedSize()
                        .offset(x: w * 0.55, y: -h * 0.02)
                }
            }
        }
        .aspectRatio(16.0 / 20.0, contentMode: .fit)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
