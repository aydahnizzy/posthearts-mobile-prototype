import SwiftUI

/// The app opens straight into the last letter you had open. Everything else
/// is reached from the side menu, which the current page slides aside to reveal.
struct RootView: View {
    @State private var store = LettersStore()
    @State private var page: Page = .letter
    @State private var showMenu: Bool = false
    @State private var isSearchingLetters: Bool = false
    @AppStorage("lastLetterId") private var lastLetterId: String = ""
    @Environment(\.scenePhase) private var scenePhase

    private enum Page { case letter, mailbox }

    /// Falls back to the most recent letter on first launch, or when the
    /// last-opened one has been deleted.
    private var currentLetter: Letter? {
        store.letters.first { $0.id.uuidString == lastLetterId } ?? store.sortedByRecency.first
    }

    var body: some View {
        SideDrawer(isOpen: $showMenu, menuFillsScreen: isSearchingLetters) {
            SideMenu(
                store: store,
                isOpen: showMenu,
                showSearch: $isSearchingLetters,
                currentLetterId: page == .letter ? currentLetter?.id : nil,
                onNewLetter: { open(store.create()) },
                onOpenInbox: { show(.mailbox) },
                onOpenLetter: open
            )
        } page: {
            ZStack {
                Theme.Background.canvas.ignoresSafeArea()

                switch page {
                case .letter:
                    if let letter = currentLetter {
                        EditorView(
                            letter: letter,
                            recentPaperIds: store.recentPaperIds,
                            isMenuOpen: showMenu,
                            onOpenMenu: openMenu,
                            onDuplicate: { open(store.duplicate(letter)) },
                            onDelete: { store.delete(letter.id) }
                        )
                            // Fresh editor state per letter.
                            .id(letter.id)
                    }
                case .mailbox:
                    MailboxView(isMenuOpen: showMenu, onOpenMenu: openMenu)
                }
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: showMenu)
        .onChange(of: currentLetter?.id, initial: true) { _, id in
            // Pin the fallback so it can't change while it's on screen, and
            // always have a letter to show.
            lastLetterId = (id ?? store.create().id).uuidString
        }
        .onChange(of: scenePhase) { _, phase in
            // Force a synchronous save before the app suspends so a Stop
            // from Xcode (or backgrounding) can't drop pending edits.
            if phase != .active {
                store.save()
            }
        }
    }

    private func openMenu() {
        withAnimation(.smooth(duration: 0.35)) { showMenu = true }
    }

    private func show(_ newPage: Page) {
        page = newPage
        slidePageBack()
    }

    private func open(_ letter: Letter) {
        lastLetterId = letter.id.uuidString
        page = .letter
        slidePageBack()
    }

    /// Building an editor can block for longer than the slide lasts, which
    /// would skip it. The new page goes in behind the strip first, and the
    /// slide starts once the main thread is free again.
    private func slidePageBack() {
        Task {
            try? await Task.sleep(for: .milliseconds(50))
            withAnimation(.smooth(duration: 0.35)) { showMenu = false }
        }
    }
}

#Preview {
    RootView()
}
