import SwiftUI

/// The sheet a pill tool opens: stickers, emojis or photo frames to add to the
/// letter.
struct AttachmentsSheet: View {
    enum Kind: CaseIterable, Identifiable {
        case stickers, emojis, frames
        var id: Self { self }

        var title: String {
            switch self {
            case .stickers: "Stickers"
            case .emojis: "Emojis"
            case .frames: "Frames"
            }
        }
    }

    @Bindable var letter: Letter
    let page: Kind
    let onPickFrame: (PhotoFrame) -> Void
    let onClose: () -> Void

    /// Starts at the iPhone Pro width, then uses the real one.
    @State private var width: CGFloat = 402
    /// Opens halfway; dragged up, nearly full height.
    @State private var detent: PresentationDetent = .medium

    init(
        letter: Letter,
        page: Kind,
        onPickFrame: @escaping (PhotoFrame) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.letter = letter
        self.page = page
        self.onPickFrame = onPickFrame
        self.onClose = onClose
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            Group {
                switch page {
                case .stickers:
                    LibraryPage(
                        width: width,
                        categories: AddOnCatalog.stickerCategories,
                        recentsKey: "recentStickers",
                        title: AddOnCatalog.title,
                        search: { AddOnCatalog.search($0, in: AddOnCatalog.stickers) },
                        onPick: { add(.sticker, $0) },
                        onSearching: expandWhileSearching
                    ) { AssetThumbnail(name: $0).scaledToFit() }
                case .emojis:
                    LibraryPage(
                        width: width,
                        categories: AddOnCatalog.emojiCategories,
                        recentsKey: "recentEmojis",
                        title: AddOnCatalog.title,
                        search: { AddOnCatalog.search($0, in: AddOnCatalog.emojis) },
                        onPick: { add(.emoji, $0) },
                        onSearching: expandWhileSearching
                    ) { AssetThumbnail(name: $0).scaledToFit() }
                case .frames:
                    LibraryPage(
                        width: width,
                        // Just the four frames: no sections, search or recents.
                        categories: [("", PhotoFrame.allCases.map(\.rawValue))],
                        title: { PhotoFrame(rawValue: $0)?.label ?? $0 },
                        onPick: { name in
                            guard let frame = PhotoFrame(rawValue: name) else { return }
                            onPickFrame(frame)
                        }
                    ) { name in
                        if let frame = PhotoFrame(rawValue: name) { FrameTile(frame: frame) }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        // The keyboard covers the bottom of the grid rather than pushing the
        // sheet up past its full height, where it turns an opaque grey.
        .ignoresSafeArea(.keyboard)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .presentationDetents([.medium, .editorFull], selection: $detent)
        .editorSheetStyle()
    }

    private var header: some View { EditorSheetTitle(title: page.title) }

    /// Searching moves the sheet to full height, so the results show above
    /// the keyboard.
    private func expandWhileSearching(_ focused: Bool) {
        guard focused else { return }
        withAnimation(.smooth(duration: 0.35)) { detent = .editorFull }
    }

    private func add(_ kind: AddOnKind, _ name: String) {
        letter.addOns.append(AddOn.random(kind: kind, assetName: name))
        onClose()
    }
}

/// Marks something that comes with Pro. Hidden for people already on Pro.
struct ProTag: View {
    /// Stored setting for whether this person is on Pro. Nothing sets it yet:
    /// there are no accounts.
    static let isProMemberKey = "isProMember"

    var showsLabel: Bool = true
    @AppStorage(isProMemberKey) private var isProMember = false

    var body: some View {
        if !isProMember { tag }
    }

    private var tag: some View {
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
            AttachmentsSheet(letter: Letter(), page: .stickers, onPickFrame: { _ in }, onClose: {})
        }
}
