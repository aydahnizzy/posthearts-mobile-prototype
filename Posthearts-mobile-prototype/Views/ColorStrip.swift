import SwiftUI

/// Row of background colors along the bottom of the screen while choosing
/// one. Tapping a color puts it behind the letter straight away.
struct ColorStrip: View {
    @Bindable var letter: Letter

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(Array(FrameColor.all.enumerated()), id: \.element.id) { index, color in
                        swatch(color, number: index + 1).id(color.id)
                    }
                }
                .padding(.horizontal, 8)
                .frame(height: PaperStrip.height)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(letter.frameColor.id, anchor: .center) }
        }
        .frame(height: PaperStrip.height)
        .sensoryFeedback(.selection, trigger: letter.frameColor)
    }

    private func swatch(_ color: FrameColor, number: Int) -> some View {
        let isSelected = letter.frameColor == color
        return Button {
            withAnimation(.easeInOut(duration: 0.3)) { letter.frameColor = color }
        } label: {
            Circle()
                .fill(color.color)
                .overlay { Circle().strokeBorder(.white, lineWidth: 2) }
                .frame(width: 40, height: 40)
                .frame(width: 48, height: 48)
                .floatingButton(in: .circle)
                // The ring turns white on the color in use.
                .overlay { Circle().strokeBorder(.white, lineWidth: 4).opacity(isSelected ? 1 : 0) }
                .contentShape(Circle())
        }
        .buttonStyle(PressableScaleStyle())
        .accessibilityLabel("Color \(number)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
