import Foundation
import CoreGraphics

enum AddOnKind: String, Codable {
    case sticker, emoji, photo
}

struct AddOn: Identifiable, Equatable, Codable {
    var id: UUID = UUID()
    let kind: AddOnKind
    /// Asset name in the bundle (without extension). For photos, the
    /// `PhotoFrame` raw value.
    let assetName: String
    /// Position in original-paper coordinates (483.73 × 682.85).
    var position: CGPoint
    /// Size in original-paper units. Default ~120 for stickers/emojis.
    var size: CGSize
    /// Rotation in radians.
    var rotation: Double
    /// Photos only: file name in `PhotoStore`, nil while the frame is empty.
    // Both photo fields must stay optional: letters saved before they existed
    // don't have them, and a failed decode resets every letter.
    var photoFile: String?
    /// Photos only: which part of the photo shows, 0...1. See `PhotoFrameView`.
    var photoOffset: CGFloat?

    var photoFrame: PhotoFrame? {
        kind == .photo ? PhotoFrame(rawValue: assetName) : nil
    }

    /// An empty photo frame at one of the web's default spots, pulled in far
    /// enough that the whole frame is on screen.
    static func photo(_ frame: PhotoFrame) -> AddOn {
        let spots: [CGPoint] = [
            CGPoint(x: -22, y: 500),
            CGPoint(x: 380, y: 500),
            CGPoint(x: -15, y: -16),
            CGPoint(x: 380, y: -23),
            CGPoint(x: 168, y: 219),
        ]
        return AddOn(
            kind: .photo,
            assetName: frame.rawValue,
            position: spots.randomElement() ?? .init(x: 168, y: 219),
            size: frame.designSize,
            rotation: 0
        )
    }

    static func random(kind: AddOnKind, assetName: String, defaultSize: CGFloat = 120) -> AddOn {
        // Match web defaults: positions span the paper edges so add-ons hang off the corners.
        let candidates: [CGPoint] = [
            CGPoint(x: -22.630675836930457, y: 623.2240437170263),
            CGPoint(x: 417.9183594964029,   y: 630.162147146283),
            CGPoint(x: -15.221022659472423, y: -16.431391681055157),
            CGPoint(x: 434.1749355635492,   y: -23.185283302158272),
            CGPoint(x: 168.0213534532374,   y: 218.86984462829736),
            CGPoint(x: 182.19104637889689,  y: 573.7188603117506),
        ]
        return AddOn(
            kind: kind,
            assetName: assetName,
            position: candidates.randomElement() ?? .init(x: 180, y: 280),
            size: CGSize(width: defaultSize, height: defaultSize),
            rotation: Double.random(in: -0.15...0.15)
        )
    }
}
