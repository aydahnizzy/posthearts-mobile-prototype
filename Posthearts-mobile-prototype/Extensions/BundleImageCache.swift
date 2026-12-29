import UIKit
import ImageIO
import UniformTypeIdentifiers

/// Bundled papers, stickers and emoji, shrunk once and kept on the device.
///
/// The originals are large (papers reach 1935 × 2732) and slow to decode. The
/// first time an image is asked for at a size it's shrunk and saved to
/// Application Support. Every later launch and every new build reads that
/// small copy instead. Files are named after the original's byte size, so a
/// changed asset gets a fresh copy.
nonisolated enum BundleImageCache {
    enum Size: Int {
        /// Grid tiles and small previews.
        case thumbnail = 330
        /// Papers on the letter, stickers on the canvas.
        case display = 1200
    }

    private static let memory: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 160 * 1024 * 1024
        return cache
    }()

    private static let directory: URL = {
        var url = URL.applicationSupportDirectory.appending(path: "BundleImages", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        // It can be rebuilt from the app, so it stays out of backups.
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
        return url
    }()

    /// Only what's already in memory. Safe to call while drawing.
    static func cached(_ name: String, _ size: Size) -> UIImage? {
        memory.object(forKey: key(name, size) as NSString)
    }

    /// From memory, then the device, then the bundle. Slow on a miss: call it
    /// off the main thread.
    static func load(_ name: String, _ size: Size) -> UIImage? {
        if let hit = cached(name, size) { return hit }
        // One decode per image at a time: the launch warm-up and a view can ask
        // for the same one together.
        let lock = lock(for: key(name, size))
        lock.lock()
        defer { lock.unlock() }
        if let hit = cached(name, size) { return hit }
        guard let image = decoded(name, size) else { return nil }
        let cost = image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0
        memory.setObject(image, forKey: key(name, size) as NSString, cost: cost)
        return image
    }

    /// Makes sure the device copies exist, without holding them in memory.
    static func warm(_ names: [String], _ size: Size) {
        for name in names {
            guard cached(name, size) == nil,
                  let source = sourceURL(for: name)
            else { continue }
            let lock = lock(for: key(name, size))
            lock.lock()
            if !FileManager.default.fileExists(atPath: fileURL(name, size, source: source).path) {
                _ = decoded(name, size)
            }
            lock.unlock()
        }
    }

    // MARK: - Private

    private static func key(_ name: String, _ size: Size) -> String { "\(name)@\(size.rawValue)" }

    private static let locksGuard = NSLock()
    nonisolated(unsafe) private static var locks: [String: NSLock] = [:]

    private static func lock(for key: String) -> NSLock {
        locksGuard.lock()
        defer { locksGuard.unlock() }
        if let lock = locks[key] { return lock }
        let lock = NSLock()
        locks[key] = lock
        return lock
    }

    private static func decoded(_ name: String, _ size: Size) -> UIImage? {
        guard let source = sourceURL(for: name) else {
            // Not a loose file: an asset catalog image, which iOS caches itself.
            return UIImage(named: name)?.preparingForDisplay()
        }
        let file = fileURL(name, size, source: source)
        if let image = read(file) { return image }

        guard let original = CGImageSourceCreateWithURL(source as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: size.rawValue,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(original, 0, options as CFDictionary) else { return nil }
        write(cgImage, to: file)
        return UIImage(cgImage: cgImage)
    }

    private static func read(_ file: URL) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(
                  source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
              )
        else { return nil }
        return UIImage(cgImage: cgImage)
    }

    private static func write(_ cgImage: CGImage, to file: URL) {
        // Written beside the target, then moved, so a half-written file is never read.
        let temporary = directory.appending(path: "\(UUID().uuidString).tmp")
        defer { try? FileManager.default.removeItem(at: temporary) }
        guard let destination = CGImageDestinationCreateWithURL(
            temporary as CFURL, UTType.png.identifier as CFString, 1, nil
        ) else { return }
        CGImageDestinationAddImage(destination, cgImage, nil)
        guard CGImageDestinationFinalize(destination) else { return }
        try? FileManager.default.removeItem(at: file)
        try? FileManager.default.moveItem(at: temporary, to: file)
    }

    private static func sourceURL(for name: String) -> URL? {
        for ext in ["webp", "png", "jpg", "jpeg"] {
            if let url = Bundle.main.url(forResource: name, withExtension: ext) { return url }
        }
        return nil
    }

    private static func fileURL(_ name: String, _ size: Size, source: URL) -> URL {
        let bytes = (try? source.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        return directory.appending(path: "\(name)-\(size.rawValue)-\(bytes).png")
    }
}

extension BundleImageCache {
    /// Run at launch. Paper tiles go into memory; everything else is saved to
    /// the device so it's quick to open later. After the first launch this
    /// finds every file already there and does next to nothing.
    static func warmAll() async {
        let papers = Paper.all.map(\.id)
        let addOns = AddOnCatalog.emojis + AddOnCatalog.stickers
        await Task.detached(priority: .utility) {
            for name in papers { _ = load(name, .thumbnail) }
            warm(papers, .display)
            warm(addOns, .thumbnail)
        }.value
    }
}
