import SwiftUI

/// Row of papers along the bottom of the screen while choosing one. Tapping a
/// paper puts it on the letter straight away.
struct PaperStrip: View {
    @Bindable var letter: Letter

    /// Height from the bottom edge of the screen to the letter's page.
    static let height: CGFloat = 99

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(Paper.all) { paper in
                        tile(paper).id(paper.id)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.top, 14)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(letter.paperId, anchor: .center) }
        }
        .frame(height: Self.height, alignment: .top)
        .sensoryFeedback(.selection, trigger: letter.paperId)
    }

    private func tile(_ paper: Paper) -> some View {
        let isSelected = letter.paperId == paper.id
        return Button {
            withAnimation(.smooth(duration: 0.2)) { letter.paperId = paper.id }
        } label: {
            thumbnail(paper)
                .frame(width: 70, height: 70)
                .background(.white.opacity(isSelected ? 0.16 : 0), in: RoundedRectangle(cornerRadius: 14))
                .overlay(alignment: .topTrailing) {
                    if paper.isPro { ProTag(showsLabel: false) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableScaleStyle())
        .accessibilityLabel(paper.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func thumbnail(_ paper: Paper) -> some View {
        if paper.id == "note-book" {
            // The real lines are too fine to see this small, so this one has
            // its own artwork, already tilted and with room for its shadow.
            Image("attachment-paper-lined")
                .resizable()
                .frame(width: 106, height: 106)
        } else {
            Color.white
                .frame(width: 26.4, height: 40)
                .overlay { AssetThumbnail(name: paper.id).scaledToFill() }
                .clipShape(RoundedRectangle(cornerRadius: 1))
                .padding(3.33)
                .background(.white, in: RoundedRectangle(cornerRadius: 3.33))
                .rotationEffect(.degrees(-3.63))
        }
    }
}
