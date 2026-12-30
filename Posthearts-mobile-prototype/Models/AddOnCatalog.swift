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

    /// Emojis by theme, in the order the picker shows them. Every emoji is in
    /// exactly one category.
    static let emojiCategories: [(name: String, items: [String])] = [
        (
            "Hearts",
            [
                "red-heart", "pink-heart-shimmer", "radiating-heart", "two-heart", "heart-letter",
                "purple-heart", "deep-purple-heart", "blue-heart", "light-blue-heart", "glass-blue-heart",
                "yellow-heart", "yellow-ish-heart", "brown-heart", "black-heart", "white-heart",
                "grey-heart",
            ]
        ),
        (
            "Faces & hands",
            ["love-eyes", "love-cat", "cover-mouth", "fere", "monkey-shy", "lip-bite", "love-hand", "fist-bump", "rock"]
        ),
        (
            "Celebrate",
            ["celebrate", "balloon", "cheers", "trophy", "rocket", "diamond-ring", "diamond", "dollar-cash"]
        ),
        (
            "Nature",
            [
                "rose", "flower", "red-flower", "sunflower", "withered-rose", "butterfly",
                "beach", "moon", "shine", "shimmer", "thunderbolt", "water-drops",
            ]
        ),
        ("Food", ["cake-slice", "chocolate", "plum", "pepper", "aubergine"]),
    ]

    /// Stickers by theme, in the order the picker shows them. Every sticker is
    /// in exactly one category.
    static let stickerCategories: [(name: String, items: [String])] = [
        (
            "Good vibes",
            [
                "love", "heart-badge", "bff", "shooting-star-badge", "okay",
                "love-yourself", "sunflower-badge", "greenhand", "good-vibes-2", "good-vibes-3",
                "share-your-love", "shine-like-a-diamond", "love-till-70s", "fun-glasses", "fun-window",
            ]
        ),
        (
            "Love",
            [
                "gabriel-love-2", "gabriel-three-hearts", "gabriel-purple-hearts", "gabriel-cupid-heart", "gabriel-cupid",
                "gabriel-heart-fingers", "gabriel-heart-and-key", "gabriel-devil-heart", "gabriel-red-lips", "gabriel-love-3",
                "gabriel-love-4", "gabriel-love-5", "gabriel-love-6", "gabriel-love-balloon", "gabriel-love-balloons",
                "gabriel-love-cloud", "gabriel-love-envelope", "gabriel-love-calender", "gabriel-love-glasses", "gabriel-love-potion",
                "gabriel-heart-cherries", "gabriel-giftbox", "gabriel-giftbox-2", "gabriel-couple", "gabriel-couple-2",
                "gabriel-couple-3", "gabriel-couple-4", "gabriel-couple-5", "gabriel-couple-6",
            ]
        ),
        (
            "Valentine's",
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
            "Wedding",
            [
                "gabriel-bride", "gabriel-engagement", "gabriel-diamond-ring", "gabriel-diamond-ring-2", "gabriel-earrings",
                "gabriel-newly-wed", "gabriel-diamond", "gabriel-heel", "gabriel-bathrobe", "gabriel-slipper",
            ]
        ),
        (
            "Food & treats",
            [
                "gabriel-cake", "gabriel-cake-2", "gabriel-cake-3", "gabriel-cake-4", "gabriel-cake-slice",
                "gabriel-cupcake", "gabriel-burger", "gabriel-chocolate", "gabriel-sweet", "gabriel-cherries",
                "gabriel-strawberry", "donut", "lollipop", "oj", "pineapple",
            ]
        ),
        (
            "Summer",
            [
                "bikini", "palmtree", "leaf", "sun-hat",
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
            "Women's Day",
            [
                "iwd-best-woman-ever", "iwd-female", "iwd-iwd", "iwd-just-a-girl", "iwd-you-ate",
            ]
        ),
        (
            "Letters",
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

    /// Flat list of every sticker name, category by category.
    static let stickers: [String] = stickerCategories.flatMap(\.items)

    /// Names with a word starting with each word of `query`. Matches on the
    /// sticker itself come before matches on its category's name.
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
        (stickerCategories + emojiCategories).flatMap { category in category.items.map { ($0, category.name) } },
        uniquingKeysWith: { first, _ in first }
    )

    private static func words(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
}
