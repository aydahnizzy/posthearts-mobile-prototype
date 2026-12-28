import SwiftUI

/// The pages `AttachmentsSheet` turns into when a card is tapped.

/// Stickers or emojis, four across, under a search field.
struct AddOnGridPage: View {
    let names: [String]
    /// The sheet's width, to spread the columns from edge to edge.
    let width: CGFloat
    let onPick: (String) -> Void

    @State private var query = ""
    @FocusState private var isSearching: Bool

    private static let itemSize: CGFloat = 56

    private var columns: [GridItem] {
        let gap = max(0, (width - 32 - Self.itemSize * 4) / 3)
        return Array(repeating: GridItem(.fixed(Self.itemSize), spacing: gap), count: 4)
    }

    private var results: [String] { AddOnCatalog.search(query, in: names) }

    var body: some View {
        VStack(spacing: 0) {
            searchField
            grid
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image("magnifying-glass")
                .renderingMode(.template)
                .accessibilityHidden(true)
            TextField("Search", text: $query, prompt: Text("Search").foregroundStyle(.white.opacity(0.5)))
                .font(.system(size: 15))
                .tracking(0.1)
                .tint(.white)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .focused($isSearching)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.white.opacity(0.5))
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, -12)
                .accessibilityLabel("Clear search")
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .frame(height: 40)
        .background(.white.opacity(0.1), in: .capsule)
        .glassEffect(.clear, in: .capsule)
        .contentShape(Capsule())
        .onTapGesture { isSearching = true }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 32) {
                ForEach(results, id: \.self) { name in
                    Button { onPick(name) } label: {
                        AssetThumbnail(name: name)
                            .scaledToFit()
                            .frame(width: Self.itemSize, height: Self.itemSize)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableScaleStyle())
                    .accessibilityLabel(AddOnCatalog.title(name))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, AttachmentsSheet.pagePadding)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .overlay(alignment: .top) {
            if results.isEmpty {
                Text("No results for “\(query)”")
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.5))
                    .padding(.horizontal, 16)
                    .padding(.top, 48)
            }
        }
        // Fade out under the header instead of cutting off.
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: AttachmentsSheet.pagePadding)
                Color.black
            }
            .ignoresSafeArea()
        }
    }
}

struct PapersPage: View {
    @Bindable var letter: Letter

    static let spacing: CGFloat = 16
    private let columns = Array(repeating: GridItem(.flexible(), spacing: spacing), count: 4)

    /// Height of all the rows, so the sheet can size itself up front.
    static func height(width: CGFloat) -> CGFloat {
        let rows = CGFloat((Paper.all.count + 3) / 4)
        let tile = (width - 32 - spacing * 3) / 4 / PaperGeometry.aspect
        return rows * (tile + 26) + (rows - 1) * 20
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: 20) {
            ForEach(Paper.all) { paper in
                let isSelected = letter.paperId == paper.id
                Button { letter.paperId = paper.id } label: {
                    VStack(spacing: 8) {
                        Color.clear
                            .aspectRatio(PaperGeometry.aspect, contentMode: .fit)
                            .overlay { AssetThumbnail(name: paper.id).scaledToFill() }
                            // Some papers are see-through, as on the letter.
                            .background(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay {
                                if isSelected {
                                    RoundedRectangle(cornerRadius: 11)
                                        .strokeBorder(.white, lineWidth: 2)
                                        .padding(-4)
                                }
                            }
                        Text(paper.displayName)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(isSelected ? 1 : 0.7))
                            .lineLimit(1)
                            .frame(height: 18)
                    }
                }
                .buttonStyle(PressableScaleStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 16)
        .sensoryFeedback(.selection, trigger: letter.paperId)
    }
}

struct FramesPage: View {
    let onPick: (PhotoFrame) -> Void

    static let height: CGFloat = 2 * (160 + 26) + 24
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 16), count: 2)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 24) {
            ForEach(PhotoFrame.allCases) { frame in
                Button { onPick(frame) } label: {
                    VStack(spacing: 8) {
                        PhotoFrameView(frame: frame, width: 124 / frame.heightRatio)
                            .rotationEffect(.degrees(3))
                            .frame(maxWidth: .infinity)
                            .frame(height: 160)
                            .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 32, style: .continuous))
                            .overlay(alignment: .topTrailing) { ProTag().padding(12) }
                        Text(frame.label)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(height: 18)
                    }
                }
                .buttonStyle(PressableScaleStyle())
            }
        }
        .padding(.horizontal, 20)
    }
}
