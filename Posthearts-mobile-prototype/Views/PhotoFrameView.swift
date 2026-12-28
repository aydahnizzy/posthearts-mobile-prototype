import SwiftUI

/// Draws a photo in one of the web's frames, or the empty frame if there's no
/// photo yet.
struct PhotoFrameView: View {
    let frame: PhotoFrame
    var photo: UIImage?
    /// Which part of the photo shows, along its longer side: 0 is the
    /// top/leading edge, 1 the bottom/trailing edge.
    var offset: CGFloat = 0
    /// Shows the cropped-off part of the photo and a grid.
    var isRepositioning = false
    var isLoading = false
    let width: CGFloat

    private var height: CGFloat { width * frame.heightRatio }
    private var unit: CGFloat { width / PhotoFrame.designWidth }

    private var photoRect: CGRect {
        let r = frame.photoRect
        return CGRect(x: r.minX * width, y: r.minY * width, width: r.width * width, height: r.height * width)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Fixed size: the uncropped photo would otherwise stretch it.
            base.frame(width: width, height: height)

            if isRepositioning, let photo {
                fitted(photo)
                    .overlay(.black.opacity(0.5))
                    .offset(photoOrigin(photo))
                    .offset(x: photoRect.minX, y: photoRect.minY)
            }

            photoArea
                .offset(x: photoRect.minX, y: photoRect.minY)

            overlay
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .if(!isRepositioning) { view in
            view.clipShape(RoundedRectangle(cornerRadius: frame.cornerRadius * unit))
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.14), radius: 4 * unit, x: 1 * unit, y: 2 * unit)
        .shadow(color: .black.opacity(0.12), radius: 0.6 * unit, x: 0.4 * unit, y: 0.6 * unit)
    }

    // MARK: - Layers

    @ViewBuilder
    private var base: some View {
        switch frame {
        case .polaroid:
            Color(hex: 0xEFECD7)
                .overlay { Image("photo-texture-polaroid").resizable() }
        case .snapshot: Color(hex: 0xF0ECD8)
        case .cabinet: Color.black
        case .vintage: Color.clear
        }
    }

    private var photoArea: some View {
        ZStack(alignment: .topLeading) {
            emptyFace
            if let photo {
                fitted(photo).offset(photoOrigin(photo))
            }
            tint
            if isRepositioning { grid }
            if isLoading {
                ProgressView()
                    .tint(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.black.opacity(0.35))
            }
        }
        .frame(width: photoRect.width, height: photoRect.height, alignment: .topLeading)
        .clipped()
        // Keeps the tint's blend mode from reaching the letter underneath.
        .compositingGroup()
    }

    @ViewBuilder
    private var emptyFace: some View {
        switch frame {
        case .polaroid: Color.black.overlay { Image("photo-empty-polaroid").resizable().scaledToFill() }
        case .vintage: Color(hex: 0x1B1310).overlay { Image("photo-empty-vintage").resizable().scaledToFill() }
        case .snapshot: Color(hex: 0x1B1310)
        case .cabinet: Color.black
        }
    }

    /// The old-photo wash on the vintage (sepia) and cabinet (faded mauve) frames.
    @ViewBuilder
    private var tint: some View {
        switch frame {
        case .polaroid, .snapshot: EmptyView()
        case .vintage:
            Color(hex: 0x944F00)
                .overlay { Image("photo-texture-vintage").resizable() }
                .compositingGroup()
                .blendMode(.color)
        case .cabinet:
            Color(hex: 0x9D8B9B).blendMode(.color)
        }
    }

    @ViewBuilder
    private var overlay: some View {
        switch frame {
        case .polaroid, .snapshot: EmptyView()
        case .vintage: Image("photo-frame-vintage").resizable().frame(width: width, height: height)
        case .cabinet: Image("photo-frame-cabinet").resizable().frame(width: width, height: height)
        }
    }

    private var grid: some View {
        Path { path in
            for i in 1...2 {
                let x = photoRect.width * CGFloat(i) / 3
                let y = photoRect.height * CGFloat(i) / 3
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: photoRect.height))
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: photoRect.width, y: y))
            }
        }
        .stroke(.white.opacity(0.5), lineWidth: 0.5)
    }

    // MARK: - Photo fit

    private func fitted(_ photo: UIImage) -> some View {
        let size = Self.filledSize(of: photo, in: photoRect.size)
        return Image(uiImage: photo)
            .resizable()
            .frame(width: size.width, height: size.height)
    }

    private func photoOrigin(_ photo: UIImage) -> CGSize {
        let excess = Self.excess(of: photo, in: photoRect.size)
        return CGSize(width: -excess.width * offset, height: -excess.height * offset)
    }

    /// How much of the photo is cropped off in each direction. At most one is
    /// non-zero, since the photo is scaled to just fill the frame.
    static func excess(of photo: UIImage, in frame: PhotoFrame, width: CGFloat) -> CGSize {
        excess(of: photo, in: CGSize(width: frame.photoRect.width * width, height: frame.photoRect.height * width))
    }

    private static func excess(of photo: UIImage, in area: CGSize) -> CGSize {
        let size = filledSize(of: photo, in: area)
        return CGSize(width: max(0, size.width - area.width), height: max(0, size.height - area.height))
    }

    private static func filledSize(of photo: UIImage, in area: CGSize) -> CGSize {
        let fill = max(area.width / photo.size.width, area.height / photo.size.height)
        return CGSize(width: photo.size.width * fill, height: photo.size.height * fill)
    }
}

#Preview {
    HStack(spacing: 16) {
        ForEach(PhotoFrame.allCases) { PhotoFrameView(frame: $0, width: 80) }
    }
}
