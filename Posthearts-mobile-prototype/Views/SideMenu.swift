import SwiftUI

/// Contents of the side drawer: top-level destinations, every letter grouped by
/// date, the account, and a search button that expands into a field. `SideDrawer` owns presentation.
struct SideMenu: View {
    let store: LettersStore
    let isOpen: Bool
    /// The search button has expanded into the field, and the menu fills the screen.
    @Binding var showSearch: Bool
    let currentLetterId: UUID?
    let onNewLetter: () -> Void
    let onOpenInbox: () -> Void
    let onOpenLetter: (Letter) -> Void

    private enum Placeholder: String, Identifiable {
        case settings, templates
        var id: String { rawValue }
    }

    @State private var placeholder: Placeholder?
    @State private var query = ""
    @FocusState private var isSearching: Bool
    /// Pulling the list down and letting go opens search too.
    @State private var pull = PullToSearch()
    @State private var scroll = ScrollPosition()
    /// Holds the list where it was let go, to glide it up from there.
    @State private var listOffset: CGFloat = 0

    var body: some View {
        let groups = store.grouped(matching: query)

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                // While searching, only the letters are left.
                if !showSearch {
                    VStack(spacing: 8) {
                        navRow("New letter", icon: "circle-plus", action: onNewLetter)
                        navRow("Inbox", icon: "IconMailbox", action: onOpenInbox)
                        navRow("Templates", icon: "box-sparkle") { placeholder = .templates }
                    }
                    .padding(.bottom, 24)
                    .overlay(alignment: .bottom) {
                        // Edge to edge, past the list's own padding.
                        Rectangle()
                            .fill(Color(hex: 0xF5F5F5))
                            .frame(height: 1)
                            .padding(.horizontal, -8)
                    }
                    .padding(.bottom, 4)
                } else if groups.isEmpty {
                    Text("No results found")
                        .font(.system(size: 13, weight: .medium))
                        .tracking(0.1)
                        .foregroundStyle(Theme.Text.default)
                        .frame(maxWidth: .infinity)
                        .frame(height: 347)
                }

                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(group.label)
                            .font(.system(size: 12, weight: .medium))
                            .tracking(0.1)
                            .foregroundStyle(Theme.Text.secondary)
                            .frame(height: 18)
                            .padding(.horizontal, 16)
                            .accessibilityAddTraits(.isHeader)

                        ForEach(group.letters) { letterRow($0) }
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 32)
            .padding(.bottom, 24)
            .offset(y: listOffset)
        }
        .scrollIndicators(.hidden)
        // Only the keyboard: search itself stays open until its x is tapped.
        .scrollDismissesKeyboard(.immediately)
        .onScrollGeometryChange(for: CGFloat.self) {
            max(0, -($0.contentOffset.y + $0.contentInsets.top))
        } action: { _, distance in
            // Nothing to pull for once search is open.
            if !showSearch { pull.scrolled(to: distance) }
        }
        .onScrollPhaseChange { old, new in
            if !showSearch, pull.phaseChanged(from: old, to: new) { openSearchFromPull() }
        }
        .scrollPosition($scroll)
        .safeAreaInset(edge: .top, spacing: 0) {
            header
                .background { tapBlocker }
                .background { edgeBlur(.top) }
                .overlay(alignment: .bottom) {
                    PullHandle(pull: pull)
                        .offset(y: 2)
                        .opacity(showSearch ? 0 : 1)
                }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !showSearch {
                avatarButton
                    .background { tapBlocker }
                    .background { edgeBlur(.bottom) }
                    .transition(.opacity)
            }
        }
        // The avatar sits 24pt from the bottom of the screen, not the safe area.
        .ignoresSafeArea(.container, edges: .bottom)
        .task(id: isOpen) {
            guard !isOpen else { return }
            isSearching = false
            // Reset once covered, so the list doesn't change in view.
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            query = ""
            showSearch = false
        }
        .sheet(item: $placeholder) { kind in
            Group {
                switch kind {
                case .settings:
                    ContentUnavailableView(
                        "Settings",
                        systemImage: "gearshape",
                        description: Text("Settings are coming soon.")
                    )
                case .templates:
                    ContentUnavailableView(
                        "Templates",
                        systemImage: "sparkles",
                        description: Text("Templates are coming soon.")
                    )
                }
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
    }

    /// Keeps rows blurred underneath from taking taps. Behind the buttons, not
    /// on their container, which would become one big button to VoiceOver.
    private var tapBlocker: some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture {}
            .accessibilityHidden(true)
    }

    private var header: some View {
        searchField
            .frame(maxWidth: .infinity, alignment: .trailing)
            .background(alignment: .leading) {
                if !showSearch {
                    Image("posthearts-logo")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 40)
                        .foregroundStyle(Theme.Icon.brand)
                        .accessibilityLabel("Posthearts")
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, showSearch ? 16 : 24)
            .padding(.top, 4)
    }

    /// Rows blur progressively as they scroll under the header and avatar,
    /// with a light wash of the menu's color so what's on top stays readable.
    private func edgeBlur(_ edge: VerticalEdge) -> some View {
        let canvas = Theme.Background.onCanvas
        let isTop = edge == .top
        return ProgressiveBlur(edge: edge)
            .overlay {
                LinearGradient(
                    colors: [canvas.opacity(0.8), canvas.opacity(0)],
                    startPoint: isTop ? .top : .bottom,
                    endPoint: isTop ? .bottom : .top
                )
            }
            .padding(isTop ? .bottom : .top, -24)
            .ignoresSafeArea(.container, edges: isTop ? .top : .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// One glass shape that stretches from a round button into the field.
    private var searchField: some View {
        HStack(spacing: 0) {
            Button { setSearch(true) } label: {
                Image("IconMagnifyingGlass")
                    .renderingMode(.template)
                    .foregroundStyle(showSearch ? Theme.Icon.primary : Theme.Text.default)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Search letters")
            .accessibilityHidden(showSearch)

            // Always there, so it can take focus the moment it's needed.
            TextField("Search", text: $query, prompt: Text("Search").foregroundStyle(Theme.Icon.primary.opacity(0.5)))
                .font(.system(size: 15))
                .tracking(0.1)
                .foregroundStyle(Theme.Text.default)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($isSearching)
                .opacity(showSearch ? 1 : 0)
                .allowsHitTesting(showSearch)
                .accessibilityHidden(!showSearch)

            if showSearch {
                // Clears the text first, then puts the field away.
                Button {
                    if query.isEmpty { setSearch(false) } else { query = "" }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.Icon.secondary)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(query.isEmpty ? "Close search" : "Clear search")
                .transition(.opacity)
            }
        }
        .frame(maxWidth: showSearch ? .infinity : 40, alignment: .leading)
        .frame(height: 40)
        .clipShape(Capsule())
        // The menu is plain white, where untinted glass all but disappears.
        // A blur under the glass frosts it further.
        .background(.ultraThinMaterial, in: .capsule)
        .glassEffect(.regular.tint(.black.opacity(0.05)).interactive(), in: .capsule)
        .contentShape(Capsule())
        .onTapGesture { setSearch(true) }
    }

    /// Swapping the list's content cancels the scroll view's own bounce and
    /// jumps it to the top. So trade the pull for an offset, which looks the
    /// same, and animate that away along with the search opening.
    private func openSearchFromPull() {
        listOffset = pull.distance
        scroll.scrollTo(edge: .top)
        Task {
            // Let that reach the screen first.
            try? await Task.sleep(for: .milliseconds(20))
            withAnimation(.smooth(duration: 0.35)) {
                listOffset = 0
                pull.release()
            }
            setSearch(true)
        }
    }

    private func setSearch(_ show: Bool) {
        withAnimation(.smooth(duration: 0.35)) { showSearch = show }
        isSearching = show
    }

    private var avatarButton: some View {
        Button { placeholder = .settings } label: {
            Image("avatar")
                .resizable()
                .scaledToFill()
                .frame(width: 40, height: 40)
                .clipShape(Circle())
                .contentShape(Circle())
        }
        .buttonStyle(PressableScaleStyle())
        .accessibilityLabel("Settings")
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 20)
        .padding(.bottom, 24)
    }

    private func navRow(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(icon)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 28, height: 28)
                    .foregroundStyle(Theme.Icon.primary)
                Text(title)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Theme.Text.default)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .frame(height: 37)
        }
        .buttonStyle(MenuRowStyle())
    }

    private func letterRow(_ letter: Letter) -> some View {
        Button { onOpenLetter(letter) } label: {
            HStack(spacing: 16) {
                LetterPreview(
                    letter: letter,
                    selectedAddOnId: .constant(nil),
                    interactive: false,
                    frameCornerRadius: 40
                )
                // Laid out large and shrunk: text set this small directly
                // hits the minimum font size and overflows the paper.
                .frame(width: 220, height: 280)
                .scaleEffect(0.1)
                .frame(width: 22, height: 28)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                Text(letter.displayTitle)
                    .font(.system(size: 15, weight: .medium))
                    .tracking(0.1)
                    .foregroundStyle(Theme.Text.default)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .frame(height: 40)
        }
        .buttonStyle(MenuRowStyle())
        .accessibilityAddTraits(letter.id == currentLetterId ? .isSelected : [])
        .contextMenu {
            Button {
                store.duplicate(letter)
            } label: {
                Label("Duplicate", image: "IconSquareDottedBehindSquare")
            }
            Button(role: .destructive) {
                store.delete(letter.id)
            } label: {
                Label("Delete", image: "IconTrashRounded")
            }
        } preview: {
            LetterPreview(
                letter: letter,
                selectedAddOnId: .constant(nil),
                interactive: false,
                frameCornerRadius: 16
            )
            .aspectRatio(850.0/1069.0, contentMode: .fit)
            .frame(width: 320)
        }
    }
}

/// Full-width row that fills in while pressed.
private struct MenuRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                configuration.isPressed ? Theme.Background.hover : .clear,
                in: RoundedRectangle(cornerRadius: 12)
            )
            .contentShape(Rectangle())
    }
}

/// Opens the side menu. Shared by every top-level page.
struct MenuButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image("IconBarsThree2")
                .renderingMode(.template)
                .frame(width: 48, height: 48)
                .contentShape(Circle())
                .floatingButton(in: .circle)
        }
        .buttonStyle(PressableScaleStyle())
        .accessibilityLabel("Menu")
    }
}
