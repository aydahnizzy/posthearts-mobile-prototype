import SwiftUI

/// Typeface for the letter, in the editor's dark sheet. Size has its own
/// slider in the editor.
struct FontPicker: View {
    @Bindable var letter: Letter

    var body: some View {
        VStack(spacing: 0) {
            EditorSheetTitle(title: "Font")

            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(PostFont.all) { font in
                        tile(font)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, Self.contentTop)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            // Fade out under the title instead of cutting off, as on Stickers.
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: Self.contentTop)
                    Color.black
                }
                .ignoresSafeArea()
            }
        }
        .sensoryFeedback(.selection, trigger: letter.fontId)
        // Opens halfway; dragged up, nearly full height, like Stickers.
        .presentationDetents([.medium, .editorFull])
        .editorSheetStyle()
    }

    /// From the title to the grid, as on Stickers.
    private static let contentTop: CGFloat = 32

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    /// The font's name set in that font. The one in use is white with dark
    /// text.
    private func tile(_ font: PostFont) -> some View {
        let isSelected = letter.fontId == font.id
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Button {
            letter.fontId = font.id
        } label: {
            Text(font.displayName)
                // The fonts' base sizes differ: bring them all to about 22pt.
                .font(font.swiftUIFont(scale: 22 / font.baseSize))
                .foregroundStyle(isSelected ? Color(hex: 0x070707) : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(isSelected ? .white : .white.opacity(0.06), in: shape)
                .contentShape(shape)
        }
        .buttonStyle(PressableScaleStyle())
        .accessibilityLabel(font.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
