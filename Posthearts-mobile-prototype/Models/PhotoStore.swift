import UIKit
import ImageIO

/// Photos added to letters, kept as files in Documents/Photos. Letters only
/// store the file name, so `letters.json` stays small.
nonisolated enum PhotoStore {
    /// Plenty for a photo that fills the letter, without keeping 48MP originals.
    private static let maxPixelSize = 1600

    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 24
        return cache
    }()

    private static var directory: URL {
        URL.documentsDirectory.appending(path: "Photos", directoryHint: .isDirectory)
    }

    /// Downsizes and saves a picked photo. Returns its file name, or nil if
    /// the data isn't an image or couldn't be written.
    static func save(_ data: Data) -> String? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }

        let image = UIImage(cgImage: cgImage)
        guard let encoded = image.heicData() ?? image.jpegData(compressionQuality: 0.85) else { return nil }

        let name = UUID().uuidString
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try encoded.write(to: directory.appending(path: name), options: .atomic)
        } catch {
            print("PhotoStore save failed: \(error)")
            return nil
        }
        cache.setObject(image, forKey: name as NSString)
        return name
    }

    static func image(named name: String) -> UIImage? {
        if let cached = cache.object(forKey: name as NSString) { return cached }
        guard let image = UIImage(contentsOfFile: directory.appending(path: name).path) else { return nil }
        cache.setObject(image, forKey: name as NSString)
        return image
    }

    /// Deletes files no letter uses any more. Runs at launch rather than on
    /// delete because duplicated letters share their photo files.
    static func removeAll(except used: Set<String>) {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for file in files where !used.contains(file.lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
