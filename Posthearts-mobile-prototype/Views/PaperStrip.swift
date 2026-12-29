import SwiftUI

/// Where the papers panel sits. Shared with the editor, which sizes the letter
/// above the panel from it.
struct PaperPanelState: Equatable {
    /// Resting height, measured from the physical bottom of the screen.
    static let restingHeight: CGFloat = 470

    /// How far the panel is dragged from its detent: down is positive.
    var drag: CGFloat = 0
    /// Pulled up to just under the status bar, over the letter.
    var isExpanded = false
    /// Expanded height: the screen below the status bar. Set by the editor.
    var fullHeight: CGFloat = 762

    /// Current height: follows the finger, with resistance past full height.
    var height: CGFloat {
        let base = isExpanded ? fullHeight : Self.restingHeight
        let proposed = base - drag
        guard proposed > fullHeight else { return max(proposed, 0) }
        let over = proposed - fullHeight
        return fullHeight + over / (1 + over / 80)
    }

    /// 0 at rest, 1 when fully expanded.
    var expansion: CGFloat {
        let range = fullHeight - Self.restingHeight
        guard range > 0 else { return 0 }
        return min(max((height - Self.restingHeight) / range, 0), 1)
    }
}

/// Panel of papers over the bottom of the screen while choosing one, with
/// search and filters above a grid that scrolls. Drag the top of it up to
/// expand it over the letter, or down to close it. Tapping a paper puts it on
/// the letter straight away.
struct PaperStrip: View {
    @Bindable var letter: Letter
    @Binding var state: PaperPanelState
    /// Papers on the person's letters, most recently edited first.
    var recentPaperIds: [String] = []
    /// Called when the panel is dragged down.
    var onDismiss: () -> Void = {}

    /// Height from the bottom edge of the screen to the letter's page.
    static let height: CGFloat = 88

    private static let columns = 4
    private static let rowSpacing: CGFloat = 24
    private static let thumb: CGFloat = 64
    /// Fade at the top of the grid, under the tabs.
    private static let fadeHeight: CGFloat = 44
    /// Settling on a detent.
    private static let snap: Animation = .spring(duration: 0.45, bounce: 0.12)

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", recents = "Recents", top = "Top", new = "New"
        var id: Self { self }
    }

    @State private var query = ""
    @State private var filter: Filter = .all
    @FocusState private var isSearching: Bool
    /// The grid is scrolled all the way up.
    @State private var isGridAtTop = true
    /// Where in a drag on the grid the panel started following it. Nil while
    /// the grid is scrolling instead.
    @State private var gridDragStart: CGFloat?
    /// The grid drag's last position, to tell which way the finger is going.
    @State private var lastGridDrag: CGFloat = 0
    /// When the grid last let go of the panel.
    @State private var panelDragEndedAt: Date?
    /// A finger is on the grid, or on the top of the panel. Reset by the
    /// system even when a drag is cancelled, which skips onEnded.
    @GestureState private var isGridTouching = false
    @GestureState private var isHeaderTouching = false
    /// Closing: the panel leaves from where it is.
    @State private var isClosing = false
    @AppStorage(ProTag.isProMemberKey) private var isProMember = false


    var body: some View {
        panel
            .frame(height: state.height, alignment: .top)
            .frame(maxHeight: .infinity, alignment: .bottom)
            // The keyboard too: it covers the grid rather than pushing the
            // panel up.
            .ignoresSafeArea(edges: .bottom)
            .onChange(of: isGridTouching) { _, touching in
                if !touching { recoverIfCancelled() }
            }
            .onChange(of: isHeaderTouching) { _, touching in
                if !touching { recoverIfCancelled() }
            }
            // Searching needs the room: expand.
            .onChange(of: isSearching) { _, searching in
                guard searching, !state.isExpanded else { return }
                withAnimation(Self.snap) {
                    state.isExpanded = true
                    state.drag = 0
                }
            }
            .sensoryFeedback(.selection, trigger: letter.paperId)
    }

    private var panel: some View {
        VStack(spacing: 0) {
            // Search and filters. The panel is dragged from here, so the grid
            // below can scroll.
            VStack(spacing: 12) {
                searchField
                filterTabs
            }
            .padding(.horizontal, 16)
            .padding(.top, 20)
            .contentShape(Rectangle())
            .gesture(dragGesture)

            ScrollView {
                grid
                    .padding(.horizontal, 16)
                    .padding(.top, Self.fadeHeight + 4)
                    .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .onScrollGeometryChange(for: Bool.self) { geo in
                geo.contentOffset.y <= -geo.contentInsets.top + 1
            } action: { _, atTop in
                isGridAtTop = atTop
            }
            // While the panel follows a drag on the grid, the grid holds still.
            .scrollDisabled(gridDragStart != nil)
            .simultaneousGesture(gridDragGesture)
            // Fade out under the tabs instead of cutting off, as on the emoji
            // page. Ends just above the badges over the first row, so nothing
            // is faded at rest.
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: Self.fadeHeight)
                    Color.black
                }
                .ignoresSafeArea()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .top) {
            Capsule()
                .fill(.white.opacity(0.7))
                .frame(width: 39, height: 4)
                .padding(.top, 4)
                // Touches go through to the drag area under it.
                .allowsHitTesting(false)
        }
        .background {
            Rectangle()
                .fill(.white.opacity(0.15))
                .background(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
        }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 38, topTrailingRadius: 38))
        .shadow(color: Color(hex: 0x070707, alpha: 0.03), radius: 1, y: 2)
        .contentShape(Rectangle())
    }

    private var searchField: some View {
        SheetSearchField(query: $query, isFocused: $isSearching)
    }

    private var filterTabs: some View {
        HStack(spacing: 12) {
            ForEach(Filter.allCases) { tab in
                let isSelected = filter == tab
                Button {
                    withAnimation(.smooth(duration: 0.25)) { filter = tab }
                } label: {
                    Text(tab.rawValue)
                        .font(.system(size: 13, weight: .medium))
                        .tracking(0.1)
                        // Selected: white with dark text.
                        .foregroundStyle(isSelected ? Color(hex: 0x070707) : .white)
                        .padding(.horizontal, 16)
                        .frame(height: 28)
                        .background(isSelected ? .white : .white.opacity(0.1), in: Capsule())
                }
                .buttonStyle(PressableScaleStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sensoryFeedback(.selection, trigger: filter)
    }

    @ViewBuilder
    private var grid: some View {
        if papers.isEmpty {
            Text(filter == .recents && query.isEmpty ? "Papers you use show up here." : "No papers found.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.Text.secondaryOnDark)
                .frame(maxWidth: .infinity)
                .padding(.top, 40)
        } else {
            VStack(spacing: Self.rowSpacing) {
                ForEach(rows, id: \.first?.id) { row in
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(0..<Self.columns, id: \.self) { column in
                            if column > 0 { Spacer(minLength: 0) }
                            if column < row.count {
                                tile(row[column])
                            } else {
                                // Keeps a short last row in the same columns.
                                Color.clear.frame(width: Self.thumb, height: 1)
                            }
                        }
                    }
                }
            }
        }
    }

    /// Papers for the chosen tab, narrowed by the search.
    private var papers: [Paper] {
        let list: [Paper] = switch filter {
        case .all: Paper.all
        case .recents: recentPaperIds.compactMap { Paper.byId[$0] }
        case .top: Paper.all.sorted { $0.uses > $1.uses }
        // The catalog lists papers in the order they were added.
        case .new: Paper.all.reversed()
        }
        let search = query.trimmingCharacters(in: .whitespaces)
        guard !search.isEmpty else { return list }
        return list.filter { $0.displayName.localizedCaseInsensitiveContains(search) }
    }

    private var rows: [[Paper]] {
        let papers = papers
        return stride(from: 0, to: papers.count, by: Self.columns).map {
            Array(papers[$0..<min($0 + Self.columns, papers.count)])
        }
    }

    // MARK: - Dragging

    /// Drag on the handle, search and tabs: the panel always follows.
    private var dragGesture: some Gesture {
        // Measured on the screen: the area it's attached to moves with the
        // panel, and its own coordinates would shift under the finger.
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .updating($isHeaderTouching) { _, touching, _ in touching = true }
            .onChanged { value in
                state.drag = value.translation.height
            }
            .onEnded { value in
                settle(
                    translation: value.translation.height,
                    predicted: value.predictedEndTranslation.height
                )
            }
    }

    /// Drag on the grid: the grid scrolls, at either height. Only once it's
    /// at the top and the finger keeps pulling down does the panel follow,
    /// within the same drag, as if dragged by its top. Pulling up never
    /// expands it from here.
    private var gridDragGesture: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                let dy = value.translation.height
                if gridDragStart == nil {
                    // Scrolled back to the top and still pulling down.
                    guard isGridAtTop, dy > lastGridDrag else {
                        lastGridDrag = dy
                        return
                    }
                    gridDragStart = dy
                }
                if let start = gridDragStart {
                    state.drag = dy - start
                }
            }
            .updating($isGridTouching) { _, touching, _ in touching = true }
            .onEnded { value in
                lastGridDrag = 0
                guard let start = gridDragStart else { return }
                gridDragStart = nil
                panelDragEndedAt = .now
                settle(
                    translation: value.translation.height - start,
                    predicted: value.predictedEndTranslation.height - start
                )
            }
    }

    /// A drag the system cancelled never reaches onEnded, which would leave
    /// the grid unable to scroll and the panel stuck where the finger left it.
    /// Checked a moment after the finger lifts, once onEnded has had its turn.
    private func recoverIfCancelled() {
        DispatchQueue.main.async {
            guard !isClosing, gridDragStart != nil || state.drag != 0 else { return }
            gridDragStart = nil
            lastGridDrag = 0
            withAnimation(Self.snap) { state.drag = 0 }
        }
    }

    /// After a drag, one step at most: from full height to resting, from
    /// resting to closed or full. Where the finger left the panel counts, plus
    /// a little for a flick.
    private func settle(translation: CGFloat, predicted: CGFloat) {
        let resting = PaperPanelState.restingHeight
        let current = state.height
        let flick = min(max(predicted - translation, -160), 160)
        let landing = current - flick

        if state.isExpanded {
            // Only closes if the finger itself pulled it well below resting.
            if current < resting - 120 {
                isClosing = true
                onDismiss()
                return
            }
        } else if landing < resting - 100 {
            isClosing = true
            onDismiss()
            return
        }
        isSearching = false
        withAnimation(Self.snap) {
            state.isExpanded = landing > (resting + state.fullHeight) / 2
            state.drag = 0
        }
    }

    // MARK: - Tiles

    private func tile(_ paper: Paper) -> some View {
        let isSelected = letter.paperId == paper.id
        let showsProTag = paper.isPro && !isProMember
        return Button {
            // The tile moved down with the panel under the finger, so letting
            // go would read as a tap on it.
            if gridDragStart != nil { return }
            if let end = panelDragEndedAt, Date.now.timeIntervalSince(end) < 0.3 { return }
            withAnimation(.smooth(duration: 0.2)) { letter.paperId = paper.id }
        } label: {
            VStack(spacing: 8) {
                thumbnail(paper)
                    .frame(width: Self.thumb, height: Self.thumb)
                    // Both hang a little past the tile's corner.
                    .overlay(alignment: .topTrailing) {
                        HStack(spacing: 2) {
                            if isSelected {
                                Image("circle-check")
                                    .renderingMode(.template)
                                    .resizable()
                                    .frame(width: 19.2, height: 19.2)
                                    .foregroundStyle(.white)
                                    // The icon's circle is 16pt of its 19.2.
                                    .padding(-1.6)
                                    .transition(.opacity)
                            }
                            if showsProTag { ProTag() }
                        }
                        .offset(x: showsProTag ? 6 : 8, y: showsProTag ? -2 : -4)
                    }

                VStack(spacing: 0) {
                    Text(paper.displayName)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(height: 18)
                    Text(paper.usesLabel)
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.Text.secondaryOnDark)
                        .frame(height: 15)
                }
                .tracking(0.1)
                .lineLimit(1)
                .fixedSize()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableScaleStyle())
        .accessibilityLabel(paper.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Small tilted sheet with a white edge, like one laid on the table.
    private func thumbnail(_ paper: Paper) -> some View {
        Group {
            if paper.id == "note-book" {
                // The real lines are too fine to see this small.
                NotebookLines()
            } else {
                AssetThumbnail(name: paper.id).scaledToFill()
            }
        }
        .frame(width: 27.6, height: 42.2)
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 1))
        .padding(3.9)
        .background(.white, in: RoundedRectangle(cornerRadius: 3.9))
        .shadow(color: .black.opacity(0.1), radius: 7.8, x: 1.56, y: 0.12)
        .shadow(color: .black.opacity(0.05), radius: 1.95, x: 1.53, y: 2.05)
        .shadow(color: .black.opacity(0.09), radius: 0.32, x: 0.4, y: 0.52)
        .rotationEffect(.degrees(-4.49))
    }
}

/// Lined notebook page drawn large enough to read at thumbnail size.
private struct NotebookLines: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0xEFEFEF)))
            for fraction in [0.365, 0.605, 0.845] {
                let y = size.height * fraction
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(line, with: .color(Color(hex: 0x91BCCC)), lineWidth: 1.27)
            }
            let x = size.width * 0.246
            var margin = Path()
            margin.move(to: CGPoint(x: x, y: 0))
            margin.addLine(to: CGPoint(x: x, y: size.height))
            context.stroke(margin, with: .color(Color(hex: 0xDAB6BA)), lineWidth: 1.27)
        }
    }
}
