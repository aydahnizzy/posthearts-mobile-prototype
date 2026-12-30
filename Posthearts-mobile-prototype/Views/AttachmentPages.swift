import SwiftUI

/// The libraries `AttachmentsSheet` shows.

/// A picker library: search, then the items in titled sections, four across:
/// recently used first, then each category. Without a search or recents key,
/// it's just the grid. Stickers, emojis and photo
/// frames all use it; items are named by a string, such as an asset name.
struct LibraryPage<Cell: View>: View {
    /// The sheet's width, to spread the columns from edge to edge.
    let width: CGFloat
    let categories: [(name: String, items: [String])]
    /// What the user calls an item, for search and VoiceOver.
    let title: (String) -> String
    /// Every item matching the query, best first. Nil hides the search field.
    let search: ((String) -> [String])?
    let onPick: (String) -> Void
    /// Called when the search field gains or loses focus.
    var onSearching: (Bool) -> Void = { _ in }
    @ViewBuilder let cell: (String) -> Cell

    /// Stored setting: the items last added, most recent first.
    @AppStorage private var recentsRaw: String
    private let keepsRecents: Bool
    @State private var query = ""
    @FocusState private var isSearching: Bool

    init(
        width: CGFloat,
        categories: [(name: String, items: [String])],
        recentsKey: String? = nil,
        title: @escaping (String) -> String,
        search: ((String) -> [String])? = nil,
        onPick: @escaping (String) -> Void,
        onSearching: @escaping (Bool) -> Void = { _ in },
        @ViewBuilder cell: @escaping (String) -> Cell
    ) {
        self.width = width
        self.categories = categories
        self.title = title
        self.search = search
        self.onPick = onPick
        self.onSearching = onSearching
        self.cell = cell
        keepsRecents = recentsKey != nil
        _recentsRaw = AppStorage(wrappedValue: "", recentsKey ?? "unusedRecents")
    }

    static var itemSize: CGFloat { 56 }
    private static var margin: CGFloat { 20 }
    /// From the search field to the first heading: 16 under the field, then
    /// 16 more.
    private static var contentTop: CGFloat { 32 }
    /// Recently used items shown above the categories: one row.
    private static var recentsOnAll: Int { 4 }

    private var columns: [GridItem] {
        let gap = max(0, (width - 2 * Self.margin - Self.itemSize * 4) / 3)
        return Array(repeating: GridItem(.fixed(Self.itemSize), spacing: gap), count: 4)
    }

    private var recents: [String] {
        guard keepsRecents else { return [] }
        let known = Set(categories.flatMap(\.items))
        return recentsRaw.split(separator: ",").map(String.init).filter { known.contains($0) }
    }

    private var isSearchActive: Bool {
        !query.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// What the grid shows: recently used, then every category. Searching
    /// shows one untitled list from every item instead.
    private var sections: [(title: String, names: [String])] {
        if isSearchActive, let search { return [("", search(query))] }
        let recent = recents.isEmpty ? [] : [("Recently used", Array(recents.prefix(Self.recentsOnAll)))]
        return recent + categories.map { ($0.name, $0.items) }
    }

    private var emptyMessage: String? {
        guard isSearchActive, sections.allSatisfy({ $0.names.isEmpty }) else { return nil }
        return "No results for \u{201C}\(query)\u{201D}"
    }

    var body: some View {
        VStack(spacing: 0) {
            if search != nil {
                SheetSearchField(query: $query, isFocused: $isSearching)
                    .padding(.horizontal, Self.margin)
                    .padding(.top, 12)
            }
            grid
        }
        .onChange(of: isSearching) { _, focused in onSearching(focused) }
    }

    private func pick(_ name: String) {
        guard keepsRecents else { return onPick(name) }
        var names = recents.filter { $0 != name }
        names.insert(name, at: 0)
        recentsRaw = names.prefix(12).joined(separator: ",")
        onPick(name)
    }

    private var grid: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 48) {
                ForEach(sections, id: \.title) { section in
                    VStack(alignment: .leading, spacing: 16) {
                        if !section.title.isEmpty {
                            Text(section.title)
                                .font(.system(size: 13, weight: .medium))
                                .tracking(0.1)
                                .foregroundStyle(.white)
                                .frame(height: 21)
                                .accessibilityAddTraits(.isHeader)
                        }
                        LazyVGrid(columns: columns, alignment: .leading, spacing: 32) {
                            ForEach(section.names, id: \.self) { name in
                                Button { pick(name) } label: {
                                    cell(name)
                                        .frame(width: Self.itemSize, height: Self.itemSize)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(PressableScaleStyle())
                                .accessibilityLabel(title(name))
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Self.margin)
            .padding(.top, Self.contentTop)
            .padding(.bottom, 24)
        }
        // Back to the top when a search starts or ends.
        .id(isSearchActive)
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .overlay(alignment: .top) {
            if let emptyMessage {
                Text(emptyMessage)
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.5))
                    .padding(.horizontal, Self.margin)
                    .padding(.top, 48)
            }
        }
        // Fade out under the search field instead of cutting off.
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: Self.contentTop)
                Color.black
            }
            .ignoresSafeArea()
        }
    }
}

/// A photo frame fitted into a library tile, tilted slightly, with its Pro tag.
struct FrameTile: View {
    let frame: PhotoFrame

    var body: some View {
        let height: CGFloat = 52
        PhotoFrameView(frame: frame, width: height / frame.heightRatio)
            .rotationEffect(.degrees(3))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Hangs past the tile's corner, like on the papers.
            .overlay(alignment: .topTrailing) { ProTag().offset(x: 12, y: -6) }
    }
}
