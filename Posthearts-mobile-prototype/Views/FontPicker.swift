import SwiftUI

/// Typeface and size for the letter, in the editor's dark sheet.
struct FontPicker: View {
    @Bindable var letter: Letter
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            EditorSheetHeader(title: "Font") { dismiss() }

            ScrollView {
                VStack(spacing: 4) {
                    ForEach(PostFont.all) { font in
                        row(font)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
            }
            .scrollIndicators(.hidden)

            sizeControl
        }
        .sensoryFeedback(.selection, trigger: letter.fontId)
        .sensoryFeedback(.selection, trigger: letter.fontSizeStep)
        .editorSheetStyle()
    }

    private func row(_ font: PostFont) -> some View {
        let isSelected = letter.fontId == font.id
        return Button {
            letter.fontId = font.id
        } label: {
            HStack(spacing: 12) {
                Text("Forever yours")
                    .font(font.swiftUIFont())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(font.displayName)
                    .font(.system(size: 12, weight: .medium))
                    .tracking(0.1)
                    .foregroundStyle(.white.opacity(isSelected ? 1 : 0.5))
                    .lineLimit(1)
            }
            .padding(.horizontal, 16)
            .frame(height: 56)
            .background(
                .white.opacity(isSelected ? 0.1 : 0),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableScaleStyle())
        .accessibilityLabel(font.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var sizeControl: some View {
        HStack(spacing: 12) {
            Text("A")
                .font(.system(size: 13, weight: .medium))
            Slider(
                value: Binding(
                    get: { Double(letter.fontSizeStep) },
                    set: { letter.fontSizeStep = Int($0.rounded()) }
                ),
                in: 1...5,
                step: 1
            )
            .tint(.white)
            .accessibilityLabel("Size")
            Text("A")
                .font(.system(size: 22, weight: .medium))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .frame(height: 56)
        .background(.white.opacity(0.1), in: Capsule())
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }
}
