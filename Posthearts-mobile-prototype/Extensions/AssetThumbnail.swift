import SwiftUI
import ImageIO

/// Small, cached version of a bundled image, decoded off the main thread.
/// Stickers and papers ship at full size, which is too slow to decode while a
/// grid of them scrolls.
struct AssetThumbnail: View {
    let name: String
    @State private var image: UIImage?

    init(name: String) {
        self.name = name
        _image = State(initialValue: ThumbnailCache.cached(name))
    }

    /// Loads thumbnails ahead of time so they're ready when first shown.
    static func preload(_ names: [String]) async {
        await Task.detached(priority: .utility) {
            for name in names { _ = ThumbnailCache.load(name) }
        }.value
    }

    var body: some View {
        Image(uiImage: image ?? UIImage())
            .resizable()
            .task(id: name) {
                guard image == nil else { return }
                let name = name
                image = await Task.detached(priority: .userInitiated) { ThumbnailCache.load(name) }.value
            }
    }
}

nonisolated private enum ThumbnailCache {
    private static let maxPixelSize = 330
    private static let cache = NSCache<NSString, UIImage>()

    static func cached(_ name: String) -> UIImage? {
        cache.object(forKey: name as NSString)
    }

    static func load(_ name: String) -> UIImage? {
        if let hit = cached(name) { return hit }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        for ext in ["webp", "png", "jpg", "jpeg"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: ext),
                  let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
            else { continue }
            let image = UIImage(cgImage: cgImage)
            cache.setObject(image, forKey: name as NSString)
            return image
        }
        return nil
    }
}
