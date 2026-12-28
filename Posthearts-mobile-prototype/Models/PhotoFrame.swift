import SwiftUI

/// The web app's four photo frames. All metrics are fractions of the frame's
/// width, taken from the web's `PhotoFrame.postcss` and `AddOns/index.ts`.
enum PhotoFrame: String, CaseIterable, Identifiable {
    case polaroid, vintage, snapshot, cabinet
    var id: String { rawValue }
    var label: String { rawValue.capitalized }

    static let designWidth: CGFloat = 144

    /// Frame height ÷ width.
    var heightRatio: CGFloat {
        switch self {
        case .polaroid: 192.35036 / 144.26215
        case .vintage: 171.18902 / 144
        case .snapshot: 162.2 / 144
        case .cabinet: 219.25830 / 144
        }
    }

    var designSize: CGSize {
        CGSize(width: Self.designWidth, height: Self.designWidth * heightRatio)
    }

    /// Where the photo sits inside the frame.
    var photoRect: CGRect {
        switch self {
        case .polaroid: rect(top: 0.0568, leading: 0.0419, trailing: 0.0419, aspect: 0.91)
        case .vintage: rect(top: 0.1138, leading: 0.076, trailing: 0.103, aspect: 0.85)
        case .snapshot: rect(top: 0.04, leading: 0.04, trailing: 0.04, aspect: 0.88)
        case .cabinet: rect(top: 0.09, leading: 0.047, trailing: 0.066, aspect: 0.653125)
        }
    }

    /// In design units at `designWidth`.
    var cornerRadius: CGFloat {
        switch self {
        case .polaroid, .snapshot: 0
        case .vintage: 5.6
        case .cabinet: 4
        }
    }

    private func rect(top: CGFloat, leading: CGFloat, trailing: CGFloat, aspect: CGFloat) -> CGRect {
        let width = 1 - leading - trailing
        return CGRect(x: leading, y: top, width: width, height: width / aspect)
    }
}
