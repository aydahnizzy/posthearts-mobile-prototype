import Foundation

/// Catalog of add-ons available in the picker. Asset names match the files in
/// `Resources/Emojis` (PNG) and `Resources/Stickers` (WebP), imported from the
/// Posthearts web app's `public/emojis` and `public/stickers` folders. Stickers
/// from packs other than `1-base` are namespaced via a pack prefix
/// (`iwd-`, `gabriel-`, `christmas-`, `valentines-`, `alphabet-`) to avoid
/// filename collisions in the flat resource bundle.
enum AddOnCatalog {
    static let emojis: [String] = [
        "aubergine", "balloon", "beach", "black-heart", "blue-heart",
        "brown-heart", "butterfly", "cake-slice", "celebrate", "cheers",
        "chocolate", "cover-mouth", "deep-purple-heart", "diamond-ring", "diamond",
        "dollar-cash", "fere", "fist-bump", "flower", "glass-blue-heart",
        "grey-heart", "heart-letter", "light-blue-heart", "lip-bite", "love-cat",
        "love-eyes", "love-hand", "monkey-shy", "moon", "pepper",
        "pink-heart-shimmer", "plum", "purple-heart", "radiating-heart", "red-flower",
        "red-heart", "rock", "rocket", "rose", "shimmer",
        "shine", "sunflower", "thunderbolt", "trophy", "two-heart",
        "water-drops", "white-heart", "withered-rose", "yellow-heart", "yellow-ish-heart",
    ]

    static let stickerPacks: [(name: String, items: [String])] = [
        (
            "Base",
            [
                "bff", "bikini", "donut", "fun-glasses", "fun-window",
                "good-vibes-2", "good-vibes-3", "greenhand", "heart-badge", "leaf",
                "lollipop", "love-till-70s", "love-yourself", "love", "oj",
                "okay", "palmtree", "pineapple", "share-your-love", "shine-like-a-diamond",
                "shooting-star-badge", "sun-hat", "sunflower-badge",
            ]
        ),
        (
            "Women",
            [
                "iwd-best-woman-ever", "iwd-female", "iwd-iwd", "iwd-just-a-girl", "iwd-you-ate",
            ]
        ),
        (
            "Love",
            [
                "gabriel-bathrobe", "gabriel-bride", "gabriel-burger", "gabriel-cake-2", "gabriel-cake-3",
                "gabriel-cake-4", "gabriel-cake-slice", "gabriel-cake", "gabriel-cherries", "gabriel-chocolate",
                "gabriel-couple-2", "gabriel-couple-3", "gabriel-couple-4", "gabriel-couple-5", "gabriel-couple-6",
                "gabriel-couple", "gabriel-cupcake", "gabriel-cupid-heart", "gabriel-cupid", "gabriel-devil-heart",
                "gabriel-diamond-ring-2", "gabriel-diamond-ring", "gabriel-diamond", "gabriel-earrings", "gabriel-engagement",
                "gabriel-giftbox-2", "gabriel-giftbox", "gabriel-heart-and-key", "gabriel-heart-cherries", "gabriel-heart-fingers",
                "gabriel-heel", "gabriel-love-2", "gabriel-love-3", "gabriel-love-4", "gabriel-love-5",
                "gabriel-love-6", "gabriel-love-balloon", "gabriel-love-balloons", "gabriel-love-calender", "gabriel-love-cloud",
                "gabriel-love-envelope", "gabriel-love-glasses", "gabriel-love-potion", "gabriel-newly-wed", "gabriel-purple-hearts",
                "gabriel-red-lips", "gabriel-slipper", "gabriel-strawberry", "gabriel-sweet", "gabriel-three-hearts",
            ]
        ),
        (
            "Christmas",
            [
                "christmas-2026-frame", "christmas-2026-gold", "christmas-2026-red", "christmas-baubles",
                "christmas-happy-holidays", "christmas-hny", "christmas-holly-berries", "christmas-i-love-you",
                "christmas-jingle-bells", "christmas-merry-christmas", "christmas-present", "christmas-ribbons",
                "christmas-seasons-greetings", "christmas-stick-candy", "christmas-tis-the-season", "christmas-tree-stars",
            ]
        ),
        (
            "Valentines",
            [
                "valentines-be-mine", "valentines-cubes", "valentines-green-love-stamp", "valentines-happy-valentines-day",
                "valentines-heart-sign", "valentines-i-love-you-2", "valentines-i-love-you", "valentines-locket",
                "valentines-love-plate", "valentines-love-sign", "valentines-love-songs", "valentines-love-stamp",
                "valentines-perfume", "valentines-red-love-stamp", "valentines-sending-you-love", "valentines-sent-with-love",
                "valentines-teddy-bears", "valentines-together-forever", "valentines-tulip-envelope", "valentines-twin-hearts",
                "valentines-two-wine-bottles", "valentines-wine-bottle", "valentines-xoxo",
            ]
        ),
        (
            "Alphabet",
            [
                "alphabet-a", "alphabet-b", "alphabet-c", "alphabet-d", "alphabet-e",
                "alphabet-f", "alphabet-g", "alphabet-h", "alphabet-i", "alphabet-j",
                "alphabet-k", "alphabet-l", "alphabet-m", "alphabet-n", "alphabet-o",
                "alphabet-p", "alphabet-q", "alphabet-r", "alphabet-s", "alphabet-t",
                "alphabet-u", "alphabet-v", "alphabet-w", "alphabet-x", "alphabet-y",
                "alphabet-z",
            ]
        ),
    ]

    /// Flat list of every sticker name across all packs.
    static let stickers: [String] = stickerPacks.flatMap(\.items)

    /// Names with a word starting with each word of `query`. Matches on the
    /// sticker itself come before matches on its pack's name.
    static func search(_ query: String, in names: [String]) -> [String] {
        let terms = words(query)
        guard !terms.isEmpty else { return names }
        func matches(_ words: [String]) -> Bool {
            terms.allSatisfy { term in words.contains { $0.hasPrefix(term) } }
        }
        let byName = names.filter { matches(words(title($0))) }
        let found = Set(byName)
        let byPack = names.filter { !found.contains($0) && matches(words(title($0) + " " + (packs[$0] ?? ""))) }
        return byName + byPack
    }

    /// Readable name, without the file name's pack prefix.
    static func title(_ name: String) -> String {
        let prefixes = ["iwd-", "gabriel-", "christmas-", "valentines-", "alphabet-"]
        let prefix = prefixes.first { name.hasPrefix($0) } ?? ""
        return name.dropFirst(prefix.count).replacingOccurrences(of: "-", with: " ")
    }

    private static let packs: [String: String] = Dictionary(
        stickerPacks.flatMap { pack in pack.items.map { ($0, pack.name) } },
        uniquingKeysWith: { first, _ in first }
    )

    private static func words(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
}
