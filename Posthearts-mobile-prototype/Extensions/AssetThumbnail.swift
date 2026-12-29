import SwiftUI

/// Small version of a bundled paper, sticker or emoji. It's decoded off the
/// main thread and kept on the device, so grids fill in straight away.
struct AssetThumbnail: View {
    let name: String
    var size: BundleImageCache.Size = .thumbnail
    @State private var image: UIImage?

    init(name: String, size: BundleImageCache.Size = .thumbnail) {
        self.name = name
        self.size = size
        _image = State(initialValue: BundleImageCache.cached(name, size))
    }

    /// Loads images ahead of time so they're ready when first shown.
    static func preload(_ names: [String], size: BundleImageCache.Size = .thumbnail) async {
        await Task.detached(priority: .utility) {
            for name in names { _ = BundleImageCache.load(name, size) }
        }.value
    }

    var body: some View {
        Image(uiImage: image ?? UIImage())
            .resizable()
            .task(id: name) {
                if let hit = BundleImageCache.cached(name, size) {
                    image = hit
                    return
                }
                let name = name, size = size
                let loaded = await Task.detached(priority: .userInitiated) {
                    BundleImageCache.load(name, size)
                }.value
                guard !Task.isCancelled else { return }
                image = loaded
            }
    }
}
