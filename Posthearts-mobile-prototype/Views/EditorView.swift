import SwiftUI
import PhotosUI

struct EditorView: View {
    @Bindable var letter: Letter
    /// Papers on the person's letters, most recently edited first.
    var recentPaperIds: [String] = []
    /// Hides the menu button while the side menu is open.
    var isMenuOpen: Bool = false
    var onOpenMenu: () -> Void = {}
    var onDuplicate: () -> Void = {}
    var onDelete: () -> Void = {}

    @State private var selectedAddOnId: UUID? = nil
    @State private var sheet: SheetKind?
    @State private var showAllTools: Bool = false
    @State private var confirmsDelete: Bool = false
    /// What's being chosen from the strip at the bottom, if anything.
    @State private var choosing: Chooser?
    /// How far the papers panel is dragged. The letter follows it.
    @State private var paperPanel = PaperPanelState()
    /// Status bar height. Measured here: the full-screen readers below see
    /// no safe area.
    @State private var safeTop: CGFloat = 0
    @State private var composing: Bool = false
    @State private var sheetProgress: CGFloat = 0
    @State private var isRecordingVoice: Bool = false
    @State private var streamingTranscript: String?
    /// Photo frame the system photo picker is choosing for.
    @State private var photoTargetId: UUID?
    @State private var showPhotoLibrary: Bool = false
    @State private var opensLibraryNext: Bool = false
    @State private var pickedPhoto: PhotosPickerItem?
    @State private var loadingPhotoId: UUID?
    @State private var photoFailed: Bool = false
    @FocusState private var inputFocused: Bool
    @Namespace private var attachmentsNamespace

    private let sheetTransition: Animation = .smooth(duration: 0.4)

    enum Chooser { case paper, color }

    enum SheetKind: Hashable, Identifiable {
        case attachments(AttachmentsSheet.Kind?)
        case font, align
        var id: Self { self }
    }

    private var showAttachments: Bool {
        if case .attachments = sheet { true } else { false }
    }

    private var isChoosingPaper: Bool { choosing == .paper }
    private var isChoosingColor: Bool { choosing == .color }
    private var isChoosing: Bool { choosing != nil }

    /// Height from the bottom edge of the screen to the page. The footer, the
    /// paper strip and the color strip all fill it.
    private let footerHeight: CGFloat = 88
    private var pageRadius: CGFloat { isChoosing ? 38 : 34 }

    /// Where the page sits, how much the letter on it is scaled, and its
    /// corners.
    private struct PageLayout {
        var rect: CGRect
        var letterScale: CGFloat
        var topRadius: CGFloat
        var bottomRadius: CGFloat
        var opacity: CGFloat = 1
        var shape: UnevenRoundedRectangle {
            UnevenRoundedRectangle(
                topLeadingRadius: topRadius,
                bottomLeadingRadius: bottomRadius,
                bottomTrailingRadius: bottomRadius,
                topTrailingRadius: topRadius
            )
        }
    }

    /// Full width above the footer, or a card between the status bar and the
    /// papers panel. The card follows the panel's drag: it grows toward the
    /// full page as the panel goes down, and shrinks into the space left when
    /// the panel is pulled up past its height.
    private func pageLayout(in size: CGSize) -> PageLayout {
        let full = PageLayout(
            rect: CGRect(x: 0, y: 0, width: size.width, height: size.height - footerHeight),
            letterScale: 1,
            topRadius: 0,
            bottomRadius: pageRadius
        )
        guard isChoosingPaper else { return full }

        let resting = PaperPanelState.restingHeight
        let panel = paperPanel.height
        // Pulled up toward full height: the card shrinks a little and fades,
        // and is gone once the panel covers it.
        let expansion = paperPanel.expansion
        // 185 × 233 on a 375pt-wide screen, with the paper at 73% of its
        // width. The full page has it at 67.5%.
        let width = size.width * 185 / 375 * (1 - 0.25 * expansion)
        let height = width * 233 / 185
        // Centered between the status bar and the panel.
        let midY = (safeTop + size.height - max(panel, resting)) / 2
        let card = PageLayout(
            rect: CGRect(x: (size.width - width) / 2, y: midY - height / 2, width: width, height: height),
            letterScale: width / size.width * 0.73 / 0.675,
            topRadius: 24,
            bottomRadius: 24,
            opacity: 1 - expansion
        )

        // Dragged down: part of the way back to the full page.
        let t = min(max((resting - panel) / resting, 0), 1)
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * t }
        return PageLayout(
            rect: CGRect(
                x: mix(card.rect.minX, full.rect.minX),
                y: mix(card.rect.minY, full.rect.minY),
                width: mix(card.rect.width, full.rect.width),
                height: mix(card.rect.height, full.rect.height)
            ),
            letterScale: mix(card.letterScale, full.letterScale),
            topRadius: mix(card.topRadius, full.topRadius),
            bottomRadius: mix(card.bottomRadius, full.bottomRadius),
            opacity: mix(card.opacity, full.opacity)
        )
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Lighter behind the papers panel.
            Rectangle()
                .fill(Color(hex: isChoosingPaper ? 0x212121 : 0x070707))
                .ignoresSafeArea()

            // The page. It ends above the footer, or above the papers.
            // A filled shape, not a clipped color: that escapes the drawer's
            // rounded corners.
            GeometryReader { geo in
                let page = pageLayout(in: geo.size)
                page.shape
                    .fill(letter.frameColor.color)
                    .frame(width: page.rect.width, height: page.rect.height)
                    .opacity(page.opacity)
                    .position(x: page.rect.midX, y: page.rect.midY)
            }
            .ignoresSafeArea()

            // White overlay scales with the sheet's openness — it's at full
            // opacity when the sheet is fully open and fades back to reveal
            // the frameColor as the user drags the sheet down.
            Color.white
                .ignoresSafeArea()
                .opacity(sheetProgress)

            // Editor chrome — fades out when the compose sheet opens so only
            // the white card + sheet are visible while typing.
            Group {
                GeometryReader { geo in
                    let page = pageLayout(in: geo.size)
                    LetterPreview(
                        letter: letter,
                        selectedAddOnId: $selectedAddOnId,
                        loadingPhotoId: loadingPhotoId,
                        onPickPhoto: pickPhoto,
                        // Paper at 67.5% of the screen width.
                        framePaddingFraction: 0.1625
                    )
                        .frame(
                            width: geo.size.width,
                            height: geo.size.width / PaperGeometry.aspect
                        )
                        // Shrinks with the page into its card.
                        .scaleEffect(page.letterScale)
                        .frame(width: page.rect.width, height: page.rect.height)
                        .clipShape(page.shape)
                        .opacity(page.opacity)
                        // Centered on the page, and nudged up so more of the
                        // letter clears the attachments panel.
                        .position(x: page.rect.midX, y: page.rect.midY)
                        .offset(y: showAttachments ? -33 : 0)
                        .animation(.smooth(duration: 0.35), value: showAttachments)
                        // The whole page takes the swipe, not just the paper.
                        .contentShape(Rectangle())
                        // Stickers and frames keep their own drags: a child's
                        // gesture wins over this one.
                        .gesture(swipeUpForAttachments)
                        .allowsHitTesting(!isChoosing)
                }
                .ignoresSafeArea()

                if isChoosingPaper && !paperPanel.isExpanded {
                    // Tapping the small letter closes the papers.
                    GeometryReader { geo in
                        let page = pageLayout(in: geo.size)
                        Color.clear
                            .contentShape(page.shape)
                            .frame(width: page.rect.width, height: page.rect.height)
                            .position(x: page.rect.midX, y: page.rect.midY)
                            .onTapGesture { finishChoosing() }
                            .accessibilityElement()
                            .accessibilityLabel("Letter")
                            .accessibilityHint("Closes the papers")
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { finishChoosing() }
                    }
                    .ignoresSafeArea()
                }

                if isChoosingColor {
                    // Tapping out of the colors counts as done. Sits under the
                    // color row and the done button, so those still work.
                    Color.clear
                        .contentShape(Rectangle())
                        .ignoresSafeArea()
                        .onTapGesture { finishChoosing() }
                        .accessibilityHidden(true)
                }

                if sheet != nil {
                    // Tap anywhere on the letter to close what's open.
                    Color.clear
                        .contentShape(Rectangle())
                        .ignoresSafeArea()
                        .onTapGesture {
                            sheet = nil
                        }
                }

                if isChoosingPaper {
                    PaperStrip(
                        letter: letter,
                        state: $paperPanel,
                        recentPaperIds: recentPaperIds,
                        onDismiss: finishChoosing
                    )
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if isChoosingColor {
                    ColorStrip(letter: letter)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .ignoresSafeArea(.container, edges: .bottom)
                        .transition(.opacity)
                } else {
                    // Both stay put: they appear and disappear without moving.
                    // The input bar fades, so it eases out as the colors come in.
                    footer
                        .transition(.identity)
                    bottomBar
                        .transition(.opacity)
                }

                VStack(spacing: 0) {
                    if isChoosingColor {
                        chooserTopBar.transition(.opacity)
                    } else if !isChoosingPaper {
                        // Nothing while choosing a paper: the panel has its
                        // own close button.
                        topActionBar.transition(.opacity)
                    }
                    Spacer()
                }
            }
            // Editor chrome opacity is the inverse of sheet openness — content
            // re-emerges as the user drags the sheet down toward dismissal.
            .opacity(1 - sheetProgress)
        }
        // Dark screen behind the papers: white status bar text.
        .lightStatusBar(isChoosingPaper)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { safeTop = $0 }
        // The screen below the status bar. The keyboard's inset adds back
        // what it takes from the height, so this holds while typing.
        .onGeometryChange(for: CGFloat.self) {
            $0.size.height + $0.safeAreaInsets.bottom
        } action: { paperPanel.fullHeight = $0 }
        .customSheet(
            isPresented: $composing,
            progress: $sheetProgress,
            title: "Express how you feel",
            backdropColor: letter.frameColor.color,
            sheetBackground: Theme.Background.onCanvas,
            leading: { undoButton }
        ) {
            composeSheetContent
        }
        .preference(
            key: DrawerSwipeDisabledKey.self,
            value: composing || isRecordingVoice || isChoosing || sheet != nil
        )
        .onChange(of: composing) { _, isComposing in
            if isComposing {
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(150))
                    // Re-check at fire time: if a streaming reveal is in
                    // progress, defer focus until the reveal completes
                    // (handled in StreamingTranscriptText.onComplete).
                    guard streamingTranscript == nil else { return }
                    inputFocused = true
                }
            } else {
                inputFocused = false
                streamingTranscript = nil
            }
        }
        .onChange(of: inputFocused) { _, isFocused in
            if !isFocused && composing {
                withAnimation(sheetTransition) {
                    composing = false
                }
            }
        }
        .sheet(item: $sheet, onDismiss: {
            // A frame was just added: go straight on to choosing its photo.
            guard opensLibraryNext else { return }
            opensLibraryNext = false
            showPhotoLibrary = true
        }) { kind in
            switch kind {
            case .attachments(let page):
                AttachmentsSheet(
                    letter: letter,
                    startingAt: page,
                    onPickFrame: addPhotoFrame,
                    onClose: { sheet = nil }
                )
                // Opened by a swipe there's no pill to zoom out of, so it
                // rises from the bottom like a plain sheet.
                .if(page != nil) {
                    $0.navigationTransition(.zoom(sourceID: kind, in: attachmentsNamespace))
                }
            case .font:     FontPicker(letter: letter).presentationDetents([.medium, .large])
            case .align:    AlignmentSheet(letter: letter).presentationDetents([.height(AlignmentSheet.height)])
            }
        }
        .photosPicker(isPresented: $showPhotoLibrary, selection: $pickedPhoto, matching: .images)
        .onChange(of: pickedPhoto) { _, item in
            guard let item, let id = photoTargetId else { return }
            pickedPhoto = nil
            loadPhoto(item, into: id)
        }
        .alert("Couldn't add that photo", isPresented: $photoFailed) {
        } message: {
            Text("Check your connection if it's stored in iCloud, or try a different photo.")
        }
        .sensoryFeedback(.impact(weight: .light), trigger: letter.frameColor)
        .sensoryFeedback(.impact(weight: .light), trigger: composing)
        .sensoryFeedback(.impact(weight: .light), trigger: showAttachments)
    }

    // MARK: - Swipe up

    /// An upward swipe on the page opens the attachments on their cards. It
    /// counts once the finger has moved, or is flung, mostly upward.
    private var swipeUpForAttachments: some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { value in
                guard sheet == nil, !composing, !isRecordingVoice else { return }
                let rise = -value.translation.height
                let flung = -value.predictedEndTranslation.height
                guard rise > abs(value.translation.width), rise > 60 || flung > 160 else { return }
                selectedAddOnId = nil
                sheet = .attachments(nil)
            }
    }

    // MARK: - Photos

    private func addPhotoFrame(_ frame: PhotoFrame) {
        let addOn = AddOn.photo(frame)
        letter.addOns.append(addOn)
        selectedAddOnId = addOn.id
        photoTargetId = addOn.id
        opensLibraryNext = true
        sheet = nil
    }

    private func pickPhoto(for id: UUID) {
        photoTargetId = id
        showPhotoLibrary = true
    }

    private func loadPhoto(_ item: PhotosPickerItem, into id: UUID) {
        loadingPhotoId = id
        Task {
            let data = try? await item.loadTransferable(type: Data.self)
            let file = await Task.detached { data.flatMap(PhotoStore.save) }.value
            if loadingPhotoId == id { loadingPhotoId = nil }
            guard let file else {
                photoFailed = true
                return
            }
            // The frame may have been deleted while the photo was loading.
            guard let index = letter.addOns.firstIndex(where: { $0.id == id }) else { return }
            letter.addOns[index].photoFile = file
            letter.addOns[index].photoOffset = nil
        }
    }

    // MARK: - Top action bar

    private var topActionBar: some View {
        HStack(alignment: .top, spacing: 8) {
            MenuButton {
                sheet = nil
                onOpenMenu()
            }
            .opacity(isMenuOpen ? 0 : 1)

            Spacer()

            toolColumn
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    /// Done button while choosing a color.
    private var chooserTopBar: some View {
        HStack(alignment: .top) {
            Spacer()

            // Not a toolButton: that names itself while the tool column is open.
            // Solid white, unlike the frosted tools, so done stands out.
            Button { finishChoosing() } label: {
                toolIcon("IconCheckmark2Medium", size: 24)
                    .foregroundStyle(.black)
                    .frame(width: 48, height: 48)
                    .background(.white, in: Circle())
                    // Figma's blur of 16 is a SwiftUI radius of 8.
                    .shadow(color: Color(hex: 0x2A2A2A, alpha: 0.1), radius: 8, y: 8)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableScaleStyle())
            .accessibilityLabel("Use color")
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private func finishChoosing() {
        Haptics.impact(.light)
        withAnimation(.smooth(duration: 0.35)) { choosing = nil }
    }

    /// The letter's styling tools. The chevron shows or hides the
    /// ones used less often.
    private var toolColumn: some View {
        VStack(spacing: 4) {
            toolButton("Papers") {
                sheet = nil
                selectedAddOnId = nil
                // Left where it was by the last close, so the panel could
                // leave from there.
                paperPanel.drag = 0
                paperPanel.isExpanded = false
                withAnimation(.smooth(duration: 0.35)) { choosing = .paper }
            } icon: {
                currentPaper
            }

            toolButton("Bg color") {
                sheet = nil
                selectedAddOnId = nil
                withAnimation(.smooth(duration: 0.35)) { choosing = .color }
            } icon: {
                Circle()
                    .fill(letter.frameColor.color)
                    .frame(width: 26, height: 26)
                    // The line sits outside the 26pt circle.
                    .padding(2)
                    .background(.white, in: Circle())
            }

            if showAllTools {
                Group {
                    toolButton("Font") { sheet = .font } icon: { toolIcon("IconText1", size: 24) }
                    toolButton("Text alignment") { sheet = .align } icon: { toolIcon("aligned-top", size: 24) }
                    moreMenu
                }
                .transition(.scale(scale: 0.6, anchor: .top).combined(with: .opacity))
            }

            Button {
                withAnimation(.smooth(duration: 0.3)) { showAllTools.toggle() }
            } label: {
                toolIcon("IconChevronDownMedium", size: 20)
                    .rotationEffect(.degrees(showAllTools ? 180 : 0))
                    .frame(width: 48, height: 32)
                    .floatingButton(in: .capsule)
                    // Taller tap target than the 32pt pill.
                    .padding(.bottom, 12)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableScaleStyle())
            .accessibilityLabel(showAllTools ? "Fewer tools" : "More tools")
        }
        .sensoryFeedback(.selection, trigger: showAllTools)
    }

    private func toolButton(
        _ label: String,
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> some View
    ) -> some View {
        Button(action: action) {
            toolCircle(icon()).overlay(alignment: .trailing) { toolLabel(label) }
        }
        .buttonStyle(PressableScaleStyle())
        .accessibilityLabel(label)
    }

    /// Name to the left of a tool, only while the column is open. Meant for an
    /// overlay, so it doesn't widen the column.
    @ViewBuilder
    private func toolLabel(_ text: String) -> some View {
        if showAllTools {
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: .black, radius: 5)
                .fixedSize()
                .padding(.trailing, 58)
                .transition(.opacity)
        }
    }

    private func toolCircle(_ icon: some View) -> some View {
        icon
            .frame(width: 48, height: 48)
            .contentShape(Circle())
            .floatingButton(in: .circle)
    }

    private func toolIcon(_ name: String, size: CGFloat) -> some View {
        Image(name)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }

    /// Small tilted sheet of the paper the letter is on.
    private var currentPaper: some View {
        AssetThumbnail(name: letter.paperId)
            // Load again when the paper changes.
            .id(letter.paperId)
            .scaledToFill()
            .frame(width: 14.4, height: 22)
            .background(.white)
            .clipShape(RoundedRectangle(cornerRadius: 2))
            .padding(2)
            .background(.white, in: RoundedRectangle(cornerRadius: 4))
            .shadow(color: .black.opacity(0.15), radius: 1.5, x: 1, y: 1)
            .rotationEffect(.degrees(-3.77))
    }

    private var moreMenu: some View {
        Menu {
            Button { onDuplicate() } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
            Button(role: .destructive) { confirmsDelete = true } label: { Label("Delete", systemImage: "trash") }
        } label: {
            toolCircle(toolIcon("dot-grid-1x3-horizontal", size: 20))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("More")
        .overlay(alignment: .trailing) { toolLabel("More").accessibilityHidden(true) }
        .confirmationDialog("Delete this letter?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Delete Letter", role: .destructive) { onDelete() }
        }
    }

    // MARK: - Bottom bar

    /// Floating input pill.
    private var bottomBar: some View {
        VStack(spacing: 12) {
            inputBar
                .background {
                    ZStack {
                        // Reaches 2pt past the pill, for the design's shadow spread.
                        Capsule()
                            .fill(.black.opacity(0.3))
                            .padding(-2)
                            .blur(radius: 10)
                        Capsule()
                            .fill(Theme.Background.onCanvas)
                    }
                }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, footerHeight + 20)
        // Fill the height so the bar reaches the safe-area edge and can
        // measure its inset from the physical bottom of the screen.
        .frame(maxHeight: .infinity, alignment: .bottom)
        // The keyboard too: the compose sheet does the typing, and the menu's
        // search keyboard would otherwise carry the bar down as it closes.
        .ignoresSafeArea(edges: .bottom)
    }

    /// Download and Send to, on the black strip under the page.
    private var footer: some View {
        HStack(spacing: 12) {
            footerButton("Download", icon: "arrow-down-16", fill: Color(hex: 0x2A2A2A), action: download)
            footerButton("Send to", icon: "IconPaperPlaneTopRight", fill: Theme.Icon.brand, action: send)
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .frame(height: footerHeight, alignment: .top)
        .frame(maxHeight: .infinity, alignment: .bottom)
        // Stays put when a keyboard comes or goes, like the bottom bar.
        .ignoresSafeArea(edges: .bottom)
    }

    private func footerButton(
        _ title: String,
        icon: String,
        fill: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .tracking(0.1)
                    .lineLimit(1)
                toolIcon(icon, size: 16)
            }
            .foregroundStyle(.white)
            .padding(.leading, 16)
            .padding(.trailing, 12)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(fill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(PressableScaleStyle())
    }

    private func send() {
        Haptics.notify(.success)
        // send action
    }

    private func download() {
        // download action
    }

    private var undoButton: some View {
        Button {
            // undo action — wired up later
        } label: {
            Image(systemName: "arrow.uturn.backward")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.Icon.hover)
                .frame(width: 32, height: 32)
                .background(Theme.Button.neutral, in: Circle())
        }
        .buttonStyle(.plain)
    }

    /// 28pt-wide slot in the pill.
    private func pillTool(
        _ label: String,
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> some View
    ) -> some View {
        Button(action: action) {
            Color.clear
                .frame(width: 28, height: 48)
                .overlay { icon() }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableScaleStyle())
        .accessibilityLabel(label)
    }

    /// Pill tool that the attachments sheet zooms out of, open on `page`.
    private func attachmentTool(
        _ page: AttachmentsSheet.Kind,
        @ViewBuilder icon: () -> some View
    ) -> some View {
        let kind = SheetKind.attachments(page)
        return pillTool(page.title, action: {
            sheet = kind
        }, icon: icon)
        // Room for artwork wider than its slot, which the source would cut off.
        .padding(.horizontal, 10)
        .matchedTransitionSource(id: kind, in: attachmentsNamespace) {
            $0.clipShape(.rect(cornerRadius: 14))
        }
        .padding(.horizontal, -10)
    }

    /// The sticker and emoji images include wide transparent margins, so they
    /// draw larger than their slot to give the artwork its designed size.
    private func pillImage(_ name: String, size: CGFloat) -> some View {
        Image(name)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }

    @ViewBuilder
    private var inputBar: some View {
        if isRecordingVoice {
            VoiceRecorderBar(
                letter: letter,
                isActive: $isRecordingVoice,
                onTranscriptReady: { transcript in
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(350))
                        streamingTranscript = transcript
                        withAnimation(sheetTransition) {
                            composing = true
                        }
                    }
                }
            )
                .transition(.opacity)
        } else {
            regularInputBar
                .transition(.opacity)
        }
    }

    private var regularInputBar: some View {
        HStack(spacing: 8) {
            Text(letter.content.isEmpty ? "Express how you feel..." : letter.content)
                .font(.system(size: 15))
                .tracking(letter.content.isEmpty ? 0 : 0.1)
                .foregroundStyle(letter.content.isEmpty ? Theme.Text.secondary : Theme.Text.default)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .padding(.leading, 16)
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(sheetTransition) {
                        composing = true
                    }
                }
                .accessibilityAddTraits(.isButton)

            if letter.content.isEmpty {
                pillTool("Record voice") {
                    withAnimation(.smooth(duration: 0.25)) {
                        isRecordingVoice = true
                    }
                    Haptics.impact(.light)
                } icon: {
                    toolIcon("voice", size: 20).foregroundStyle(Theme.Icon.hover)
                }
            }

            attachmentTool(.stickers) { pillImage("Icon-button-1", size: 57.8).offset(x: 1.3, y: 0.4) }
            attachmentTool(.emojis) { pillImage("Icon-button-3", size: 58.3).offset(x: 1.1, y: 0.3) }
            attachmentTool(.frames) {
                PhotoFrameView(frame: .cabinet, width: 16.2)
                    .overlay {
                        RoundedRectangle(cornerRadius: 0.8).strokeBorder(.black, lineWidth: 0.6)
                    }
                    .rotationEffect(.degrees(-5.3))
            }
        }
        .padding(.trailing, 16)
        .frame(height: 48)
    }

    /// Body of the compose CustomSheet — multiline TextField + a floating
    /// trash button at the bottom-right when there's content. The keyboard is
    /// auto-shown via the `composing` change handler on the EditorView body.
    private var composeSheetContent: some View {
        ZStack(alignment: .bottomTrailing) {
            // TextEditor scrolls internally and keeps the cursor visible
            // above the keyboard automatically, so it doesn't fight a parent
            // ScrollView's gestures the way TextField(axis: .vertical) did.
            TextEditor(text: $letter.content)
                .focused($inputFocused)
                .font(.system(size: 16))
                .lineSpacing(5)
                .foregroundStyle(Theme.Text.default)
                .tint(Theme.Text.default)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .opacity(streamingTranscript == nil ? 1 : 0)
                .disabled(streamingTranscript != nil)

            if let streaming = streamingTranscript {
                StreamingTranscriptText(
                    text: streaming,
                    onComplete: {
                        letter.content = streaming
                        streamingTranscript = nil
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(50))
                            inputFocused = true
                        }
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }

            if !letter.content.isEmpty && streamingTranscript == nil {
                Button {
                    letter.content = ""
                    Haptics.impact(.medium)
                } label: {
                    Image("trash-can")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 20, height: 20)
                        .foregroundStyle(Theme.Icon.hover)
                        .frame(width: 32, height: 32)
                        .background(Theme.Background.onCanvas, in: Circle())
                        .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 0)
                }
                .buttonStyle(.plain)
                .padding(16)
            }
        }
    }
}

struct AlignmentSheet: View {
    @Bindable var letter: Letter
    @Environment(\.dismiss) private var dismiss

    /// Header, tiles and the space around them.
    static let height: CGFloat = 20 + 32 + 24 + 88 + 32

    var body: some View {
        VStack(spacing: 24) {
            EditorSheetHeader(title: "Text alignment") { dismiss() }

            HStack(spacing: 12) {
                ForEach(ContentAlignment.allCases) { a in
                    tile(a)
                }
            }
            .padding(.horizontal, 16)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .sensoryFeedback(.selection, trigger: letter.contentAlignment)
        .editorSheetStyle()
    }

    private func tile(_ a: ContentAlignment) -> some View {
        let isSelected = letter.contentAlignment == a
        return Button { letter.contentAlignment = a } label: {
            VStack(spacing: 8) {
                Image(systemName: icon(for: a))
                    .font(.system(size: 20, weight: .medium))
                Text(a.label)
                    .font(.system(size: 12, weight: .medium))
                    .tracking(0.1)
            }
            .foregroundStyle(.white.opacity(isSelected ? 1 : 0.7))
            .frame(maxWidth: .infinity)
            .frame(height: 88)
            .background(
                .white.opacity(isSelected ? 0.2 : 0.1),
                in: RoundedRectangle(cornerRadius: 24, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableScaleStyle())
        .accessibilityLabel(a.label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func icon(for a: ContentAlignment) -> String {
        switch a {
        case .top: return "arrow.up.to.line"
        case .center: return "arrow.up.and.down"
        case .bottom: return "arrow.down.to.line"
        }
    }
}

#Preview {
    EditorView(letter: Letter())
}
