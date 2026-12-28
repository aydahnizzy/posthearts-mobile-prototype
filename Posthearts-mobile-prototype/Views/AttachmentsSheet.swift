import SwiftUI

/// The sheet opened from the pill. It starts on the cards, and tapping one
/// turns this same sheet into that picker, growing or shrinking to fit.
struct AttachmentsSheet: View {
    enum Kind: CaseIterable, Identifiable {
        case stickers, papers, emojis, frames
        var id: Self { self }

        var title: String {
            switch self {
            case .stickers: "Stickers"
            case .papers: "Papers"
            case .emojis: "Emojis"
            case .frames: "Frames"
            }
        }
    }

    @Bindable var letter: Letter
    let onPickFrame: (PhotoFrame) -> Void
    let onClose: () -> Void

    /// The open picker, or nil on the cards.
    @State private var page: Kind?
    /// Starts at the iPhone Pro width, then uses the real one.
    @State private var width: CGFloat = 402
    /// One height at rest, two while resizing: the sheet only animates between
    /// heights it already has, and jumps if its only height is replaced.
    @State private var detents: Set<PresentationDetent>
    @State private var selectedDetent: PresentationDetent

    init(
        letter: Letter,
        startingAt page: Kind? = nil,
        onPickFrame: @escaping (PhotoFrame) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.letter = letter
        self.onPickFrame = onPickFrame
        self.onClose = onClose
        _page = State(initialValue: page)
        let detent = Self.detent(for: page, width: 402)
        _detents = State(initialValue: [detent])
        _selectedDetent = State(initialValue: detent)
    }

    static let pagePadding: CGFloat = 24
    /// Space above the title row: the pickers sit a little higher.
    private static func headerInset(for page: Kind?) -> CGFloat { page == nil ? 20 : 16 }

    /// Fixed-size pages fit their content. The long grids fill the screen up
    /// to the editor's top buttons.
    private static func detent(for page: Kind?, width: CGFloat) -> PresentationDetent {
        let content: CGFloat
        switch page {
        case .stickers, .emojis: return .custom(BelowTopBarDetent.self)
        case nil: content = 2 * ((width - 56) / 2 + 26) + 24
        case .papers: content = PapersPage.height(width: width)
        case .frames: content = FramesPage.height
        }
        return .height((headerInset(for: page) + 32 + pagePadding + content + 32).rounded())
    }

    private let columns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16),
    ]

    var body: some View {
        VStack(spacing: 0) {
            header

            ZStack(alignment: .top) {
                switch page {
                case nil:
                    cards.padding(.top, Self.pagePadding).transition(.blurReplace)
                case .stickers:
                    AddOnGridPage(names: AddOnCatalog.stickers, width: width) { add(.sticker, $0) }.transition(.blurReplace)
                case .emojis:
                    AddOnGridPage(names: AddOnCatalog.emojis, width: width) { add(.emoji, $0) }.transition(.blurReplace)
                case .papers:
                    PapersPage(letter: letter).padding(.top, Self.pagePadding).transition(.blurReplace)
                case .frames:
                    FramesPage(onPick: onPickFrame).padding(.top, Self.pagePadding).transition(.blurReplace)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { newWidth in
            guard newWidth != width else { return }
            width = newWidth
            selectedDetent = Self.detent(for: page, width: newWidth)
            detents = [selectedDetent]
        }
        .sensoryFeedback(.impact(weight: .light), trigger: page)
        .fullWidthSheet()
        // The papers are big files that would otherwise pop in blank.
        .task { await AssetThumbnail.preload(Paper.all.map(\.id)) }
        .overlay(alignment: .top) {
            // The system indicator follows the app's light mode and shows black.
            Capsule()
                .fill(.white.opacity(0.7))
                .frame(width: 39, height: 4)
                .padding(.top, 4)
                .opacity(page == nil ? 1 : 0)
                .accessibilityHidden(true)
        }
        .environment(\.colorScheme, .dark)
        .presentationDetents(detents, selection: $selectedDetent)
        .presentationDragIndicator(.hidden)
        // No custom corner radius: the system matches the bottom corners to the
        // device's own.
        .presentationBackgroundInteraction(.enabled)
        .presentationBackground {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(.black.opacity(0.55))
                // Shrinking resizes this ahead of the sheet; the extra depth
                // keeps the bottom covered until the sheet catches up.
                .padding(.bottom, -500)
                .environment(\.colorScheme, .dark)
        }
    }

    private var header: some View {
        ZStack {
            Text(page?.title ?? "Attachments")
                .font(.system(size: 15, weight: .medium))
                .tracking(0.1)
                .foregroundStyle(.white)
                .id(page)
                .transition(.blurReplace)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 32)
        .overlay(alignment: .leading) {
            Button {
                if page == nil { onClose() } else { show(nil) }
            } label: {
                ZStack {
                    Image(page == nil ? "IconCrossMedium" : "IconChevronLeftMedium")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 20, height: 20)
                        .id(page == nil)
                        .transition(.blurReplace)
                }
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(.white.opacity(0.1), in: .circle)
                .glassEffect(.clear.interactive(), in: .circle)
                // Grow the tap target without moving the icon.
                .padding(6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(-6)
            .accessibilityLabel(page == nil ? "Close" : "Back")
        }
        .padding(.horizontal, Self.headerInset(for: page))
        .padding(.top, Self.headerInset(for: page))
    }

    private func show(_ page: Kind?) {
        let target = Self.detent(for: page, width: width)
        detents.insert(target)
        withAnimation(.smooth(duration: 0.35)) { self.page = page }
        Task {
            // Let the sheet take in the new height before moving to it.
            try? await Task.sleep(for: .milliseconds(20))
            guard self.page == page else { return }
            selectedDetent = target
            // Then drop the old one so the sheet can't be dragged back to it.
            try? await Task.sleep(for: .milliseconds(600))
            guard self.page == page else { return }
            selectedDetent = target
            detents = [target]
        }
    }

    private func add(_ kind: AddOnKind, _ name: String) {
        letter.addOns.append(AddOn.random(kind: kind, assetName: name))
        onClose()
    }

    // MARK: - Cards

    private var cards: some View {
        LazyVGrid(columns: columns, spacing: 24) {
            ForEach(Kind.allCases) { kind in
                Button { show(kind) } label: { card(kind) }
                    .buttonStyle(PressableScaleStyle())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(kind.title)
                    .accessibilityAddTraits(.isButton)
            }
        }
        .padding(.horizontal, 20)
    }

    /// Card size in the design. Artwork is placed at its designed position on
    /// this canvas, then scaled to the real card, so it fills any iPhone alike.
    private static let canvas: CGFloat = 159.5

    private func card(_ kind: Kind) -> some View {
        VStack(spacing: 8) {
            Color.white.opacity(0.1)
                .aspectRatio(1, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                .overlay {
                    GeometryReader { proxy in
                        ZStack { artwork(for: kind) }
                            .frame(width: Self.canvas, height: Self.canvas)
                            .scaleEffect(proxy.size.width / Self.canvas, anchor: .topLeading)
                    }
                }

            Text(kind.title)
                .font(.system(size: 12, weight: .medium))
                .tracking(0.1)
                .foregroundStyle(.white)
                .frame(height: 18)
        }
    }

    @ViewBuilder
    private func artwork(for kind: Kind) -> some View {
        switch kind {
        case .stickers:
            addOn("gabriel-heel", width: 42.8, angle: 9, x: 43, y: 37.2)
            addOn("gabriel-burger", width: 53.1, x: 111, y: 50.8)
            addOn("gabriel-purple-hearts", width: 60.9, x: 47, y: 105)
            addOn("gabriel-diamond", width: 58.1, x: 109.2, y: 120.5)
        case .papers:
            paper("attachment-paper-lined", x: 48, y: 44.5)
            paper("attachment-paper-kisses", angle: 6.4, x: 111.5, y: 44.3)
            paper("attachment-paper-burnt", x: 47.8, y: 116)
            flowersPaper.position(x: 111.5, y: 107.8)
        case .emojis:
            addOn("flower", width: 45.2, angle: 9, x: 46, y: 41.5)
            systemEmoji("🌴", size: 45.5, angle: -9.4, x: 114, y: 42.5)
            addOn("sunflower", width: 45.2, angle: -7.5, x: 46, y: 107)
            systemEmoji("🥳", size: 44, x: 113.7, y: 114.5)
        case .frames:
            photoFrame(.polaroid, width: 36, angle: -5, x: 45.4, y: 42.6)
            photoFrame(.vintage, width: 37.6, angle: 2.9, x: 113.7, y: 42.3)
            photoFrame(.snapshot, width: 42.6, angle: 3.6, x: 52.3, y: 112.8)
            photoFrame(.cabinet, width: 32.5, angle: 11.3, x: 108.2, y: 108.2)
        }
    }

    /// A sticker or emoji from the add-on library.
    private func addOn(_ name: String, width: CGFloat, angle: Double = 0, x: CGFloat, y: CGFloat) -> some View {
        AddOnImage(name: name)
            .scaledToFit()
            .frame(width: width)
            .rotationEffect(.degrees(angle))
            .position(x: x, y: y)
    }

    /// For the design's two emoji that aren't in the add-on library.
    private func systemEmoji(_ emoji: String, size: CGFloat, angle: Double = 0, x: CGFloat, y: CGFloat) -> some View {
        Text(emoji)
            .font(.system(size: size))
            .fixedSize()
            .rotationEffect(.degrees(angle))
            .position(x: x, y: y)
    }

    /// Paper tiles are exported on a 110pt canvas, leaving room for shadows.
    /// `angle` is on top of the tilt already in the artwork.
    private func paper(_ name: String, angle: Double = 0, x: CGFloat, y: CGFloat) -> some View {
        Image(name)
            .resizable()
            .frame(width: 110, height: 110)
            .rotationEffect(.degrees(angle))
            .position(x: x, y: y)
    }

    /// The full paper is 1452 × 2049, so shrink it once instead of per render.
    private static let flowersImage = UIImage(named: "flowers")?
        .preparingThumbnail(of: CGSize(width: 145, height: 205))

    private var flowersPaper: some View {
        Image(uiImage: Self.flowersImage ?? UIImage())
            .resizable()
            .scaledToFill()
            .frame(width: 30.2, height: 42.7)
            .clipShape(RoundedRectangle(cornerRadius: 3.3))
            .padding(3.3)
            .background(.white, in: RoundedRectangle(cornerRadius: 6.6))
            .shadow(color: .black.opacity(0.12), radius: 3, x: 1, y: 1.5)
            .rotationEffect(.degrees(6.4))
    }

    private func photoFrame(_ frame: PhotoFrame, width: CGFloat, angle: Double, x: CGFloat, y: CGFloat) -> some View {
        PhotoFrameView(frame: frame, width: width)
            .rotationEffect(.degrees(angle))
            .position(x: x, y: y)
    }
}

/// Leaves the editor's top buttons visible above the sheet.
private struct BelowTopBarDetent: CustomPresentationDetent {
    static func height(in context: Context) -> CGFloat? {
        context.maxDetentValue - 62
    }
}

struct ProTag: View {
    var showsLabel: Bool = true

    var body: some View {
        HStack(spacing: 3) {
            Image("diamond")
                .renderingMode(.template)
                .resizable()
                .frame(width: showsLabel ? 12 : 13, height: showsLabel ? 12 : 13)
            if showsLabel {
                Text("Pro")
                    .font(.system(size: 10, weight: .medium))
                    .tracking(0.1)
                    .fixedSize()
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 4)
        .frame(height: showsLabel ? 16 : 17.5)
        .background(
            LinearGradient(
                colors: [Color(hex: 0xFC4EB7), Color(hex: 0x5C59ED)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: Capsule()
        )
    }
}

#Preview {
    Color.pink
        .ignoresSafeArea()
        .sheet(isPresented: .constant(true)) {
            AttachmentsSheet(letter: Letter(), onPickFrame: { _ in }, onClose: {})
        }
}
