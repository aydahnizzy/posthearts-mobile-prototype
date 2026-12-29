import SwiftUI

/// A sticker or emoji at full display size, from the on-device copy.
/// Stickers ship as `.webp` to keep the bundle small, which is slow to decode,
/// so each is decoded once and saved as it's needed.
struct AddOnImage: View {
    let name: String

    var body: some View {
        AssetThumbnail(name: name, size: .display)
    }
}
