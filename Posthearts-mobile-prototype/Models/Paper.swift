import SwiftUI

struct Paper: Identifiable, Equatable {
    let id: String  // also the asset name (e.g., "brown")
    let displayName: String
    let padding: EdgeInsets       // in original 483.73-wide paper coordinates
    let cornerRadius: CGFloat
    let textColor: Color?         // nil = use default ink
    let isPro: Bool
    /// How many times people have used this paper.
    let uses: Int

    /// `uses` in short form, as in "2.4k".
    var usesLabel: String {
        uses.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)))
            .replacingOccurrences(of: "K", with: "k")
    }

    static func make(
        _ id: String,
        _ name: String,
        top: CGFloat, bottom: CGFloat, left: CGFloat, right: CGFloat,
        radius: CGFloat = 16,
        textColor: Color? = nil,
        pro: Bool = false,
        uses: Int
    ) -> Paper {
        Paper(
            id: id,
            displayName: name,
            padding: EdgeInsets(top: top, leading: left, bottom: bottom, trailing: right),
            cornerRadius: radius,
            textColor: textColor,
            isPro: pro,
            uses: uses
        )
    }

    // Made-up counts until the server sends real ones.
    static let all: [Paper] = [
        .make("brown",       "Brown",       top: 39.81, bottom: 38.04, left: 32.42, right: 21.57, uses: 12_480),
        .make("pink",        "Pink",        top: 39.81, bottom: 38.04, left: 32.42, right: 21.57, uses: 8_730),
        .make("note-book",   "Notebook",    top: 47,    bottom: 66.5,  left: 55,    right: 21.73, pro: true, uses: 3_150),
        .make("a4-paper",    "A4 Paper",    top: 39.81, bottom: 38.04, left: 32.42, right: 21.57, uses: 21_604),
        .make("old-flower",  "Old flower",  top: 38.01, bottom: 98.84, left: 26.02, right: 27.98,
              textColor: Color(h: 0, s: 47, l: 24), uses: 947),
        .make("burnt-paper", "Burnt paper", top: 39.81, bottom: 38.04, left: 32.42, right: 21.57, pro: true, uses: 5_382),
        .make("kisses",      "Kisses",      top: 29.05, bottom: 41.95, left: 22.85, right: 30.41,
              textColor: Color(h: 0, s: 100, l: 28), pro: true, uses: 2_418),
        .make("carton",      "Carton",      top: 39.98, bottom: 41.95, left: 27.87, right: 26.13,
              textColor: Color(h: 242, s: 70, l: 21), uses: 1_276),
        .make("flowers",     "Flowers",     top: 38,    bottom: 72.85, left: 26.7,  right: 27.3,
              textColor: Color(h: 0, s: 35, l: 33), pro: true, uses: 4_061),
        .make("pink-stars",  "Pink stars",  top: 30.98, bottom: 35.87, left: 27.96, right: 26.04,
              textColor: Color(h: 316, s: 94, l: 33), uses: 689),
        .make("lovers",      "Lovers",      top: 37.98, bottom: 72.87, left: 27.7,  right: 26.3,
              textColor: Color(h: 331, s: 80, l: 29), uses: 7_935),
        .make("red-end",     "Red end",     top: 48.83, bottom: 88.02, left: 30,    right: 27.32,
              textColor: Color(h: 359, s: 89, l: 51), uses: 1_853),
    ]

    static let byId: [String: Paper] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
}

/// Original paper canvas dimensions (web reference).
enum PaperGeometry {
    static let designWidth: CGFloat = 483.73
    static let designHeight: CGFloat = 682.85
    static let aspect: CGFloat = designWidth / designHeight
}
