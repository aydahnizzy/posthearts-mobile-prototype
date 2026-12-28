import SwiftUI
import PhotosUI

struct EditorView: View {
    @Bindable var letter: Letter
    /// Hides the menu button while the side menu is open.
    var isMenuOpen: Bool = false
    var onOpenMenu: () -> Void = {}
    var onDuplicate: () -> Void = {}
    var onDelete: () -> Void = {}

    @State private var selectedAddOnId: UUID? = nil
    @State private var sheet: SheetKind?
    @State private var showColorPopover: Bool = false
    @State private var showAllTools: Bool = false
    @State private var confirmsDelete: Bool = false
    /// The paper to go back to on cancel. Set while choosing a paper.
    @State private var paperBefore: String?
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

    private let popoverSpring: Animation = .spring(response: 0.4, dampingFraction: 0.6)
    private let sheetTransition: Animation = .smooth(duration: 0.4)

    enum SheetKind: Hashable, Identifiable {
        case attachments(AttachmentsSheet.Kind?)
        case font, align
        var id: Self { self }
    }

    private var showAttachments: Bool {
        if case .attachments = sheet { true } else { false }
    }

    private var isChoosingPaper: Bool { paperBefore != nil }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(hex: 0x070707)
                .ignoresSafeArea()

            // The page. It shrinks up to make room for the papers.
            // A filled shape, not a clipped color: that escapes the drawer's
            // rounded corners.
            UnevenRoundedRectangle(
                bottomLeadingRadius: isChoosingPaper ? 34 : 0,
                bottomTrailingRadius: isChoosingPaper ? 34 : 0
            )
                .fill(letter.frameColor.color)
                .padding(.bottom, isChoosingPaper ? PaperStrip.height : 0)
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
                        .frame(maxHeight: .infinity)
                        // Nudge up so more of the letter clears the panel.
                        .offset(y: isChoosingPaper ? -PaperStrip.height / 2 : showAttachments ? -33 : 0)
                        .animation(.smooth(duration: 0.35), value: showAttachments)
                        .allowsHitTesting(!isChoosingPaper)
                }
                .ignoresSafeArea()

                if showColorPopover || showAttachments {
                    // Tap anywhere on the letter to close what's open.
                    Color.clear
                        .contentShape(Rectangle())
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(popoverSpring) { showColorPopover = false }
                            if showAttachments { sheet = nil }
                        }
                }

                if isChoosingPaper {
                    PaperStrip(letter: letter)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .ignoresSafeArea(.container, edges: .bottom)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    bottomBar
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                VStack(spacing: 0) {
                    if isChoosingPaper {
                        paperTopBar.transition(.opacity)
                    } else {
                        topActionBar.transition(.opacity)
                    }
                    Spacer()
                }
            }
            // Editor chrome opacity is the inverse of sheet openness — content
            // re-emerges as the user drags the sheet down toward dismissal.
            .opacity(1 - sheetProgress)
        }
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
            value: composing || isRecordingVoice || isChoosingPaper || sheet != nil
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
                .navigationTransition(.zoom(sourceID: kind, in: attachmentsNamespace))
            case .font:     FontPicker(letter: letter).presentationDetents([.medium, .large])
            case .align:    AlignmentSheet(letter: letter).presentationDetents([.height(220)])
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
        .sensoryFeedback(.selection, trigger: showColorPopover)
        .sensoryFeedback(.impact(weight: .light), trigger: showAttachments)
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

    // MARK: - Color popover

    private var colorPopover: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(FrameColor.all) { color in
                    Button {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            letter.frameColor = color
                        }
                    } label: {
                        Circle()
                            .fill(color.color)
                            .frame(width: 32, height: 32)
                            .overlay(
                                Circle()
                                    .strokeBorder(.white, lineWidth: letter.frameColor == color ? 3 : 0)
                                    .padding(2)
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(.black.opacity(0.5), lineWidth: 1.5)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .clipShape(Capsule())
        .background {
            Capsule()
                .fill(Theme.Background.onCanvas)
                .shadow(color: Color(hex: 0x2A2A2A, alpha: 0.15), radius: 12, x: 0, y: 4)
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

    /// Cancel and confirm while choosing a paper.
    private var paperTopBar: some View {
        HStack(alignment: .top) {
            Button { finishChoosingPaper(keep: false) } label: {
                toolIcon("IconCrossLarge", size: 20)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                    .floatingButton(in: .circle)
            }
            .buttonStyle(PressableScaleStyle())
            .accessibilityLabel("Cancel")

            Spacer()

            toolButton("Use paper") { finishChoosingPaper(keep: true) } icon: {
                toolIcon("IconCheckmark2Medium", size: 24)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private func finishChoosingPaper(keep: Bool) {
        Haptics.impact(.light)
        withAnimation(.smooth(duration: 0.35)) {
            if !keep, let paperBefore { letter.paperId = paperBefore }
            paperBefore = nil
        }
    }

    /// Send plus the letter's styling tools. The chevron shows or hides the
    /// ones used less often.
    private var toolColumn: some View {
        VStack(spacing: 4) {
            toolButton("Send") {
                Haptics.notify(.success)
                // send action
            } icon: {
                toolIcon("IconPaperPlaneTopRight", size: 20)
            }

            toolButton("Papers") {
                sheet = nil
                selectedAddOnId = nil
                withAnimation(.smooth(duration: 0.35)) {
                    showColorPopover = false
                    paperBefore = letter.paperId
                }
            } icon: {
                currentPaper
            }

            toolButton("Bg color") {
                sheet = nil
                withAnimation(popoverSpring) { showColorPopover.toggle() }
            } icon: {
                Circle()
                    .fill(letter.frameColor.color)
                    .frame(width: 28, height: 28)
                    // The line sits outside the 28pt circle.
                    .padding(2)
                    .background(.white, in: Circle())
            }

            if showAllTools {
                Group {
                    toolButton("Font") { sheet = .font } icon: { toolIcon("IconText1", size: 24) }
                    toolButton("Text alignment") { sheet = .align } icon: { toolIcon("aligned-top", size: 24) }
                    toolButton("Download") {
                        // download action
                    } icon: {
                        toolIcon("arrow-down", size: 20)
                    }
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
                .shadow(color: .black.opacity(0.5), radius: 0.5, y: 1)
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
            .clipped()
            .padding(2)
            .background(.white, in: RoundedRectangle(cornerRadius: 1.86))
            .shadow(color: .black.opacity(0.15), radius: 1.5, x: 1, y: 1)
            .rotationEffect(.degrees(-3.77))
    }

    private var moreMenu: some View {
        Menu {
            Button { onDuplicate() } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
            Button(role: .destructive) { confirmsDelete = true } label: { Label("Delete", systemImage: "trash") }
        } label: {
            toolCircle(toolIcon("three-dots", size: 20))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("More")
        .overlay(alignment: .trailing) { toolLabel("More").accessibilityHidden(true) }
        .confirmationDialog("Delete this letter?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Delete Letter", role: .destructive) { onDelete() }
        }
    }

    // MARK: - Bottom bar

    /// Floating input pill, with the color row stacked above it when open.
    private var bottomBar: some View {
        VStack(spacing: 12) {
            if showColorPopover {
                colorPopover
                    .transition(.scale(scale: 0.8, anchor: .bottom).combined(with: .opacity))
            }

            inputBar
                .background {
                    Capsule()
                        .fill(Theme.Background.onCanvas)
                        .shadow(color: Color(hex: 0x595959, alpha: 0.3), radius: 9)
                }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
        // Fill the height so the bar reaches the safe-area edge and can
        // measure its 24pt inset from the physical bottom of the screen.
        .frame(maxHeight: .infinity, alignment: .bottom)
        .ignoresSafeArea(.container, edges: .bottom)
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
            withAnimation(popoverSpring) { showColorPopover = false }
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
                    toolIcon("voice", size: 18).foregroundStyle(Theme.Icon.hover)
                }
            }

            attachmentTool(.stickers) { pillImage("Icon-button-1", size: 67.2) }
            attachmentTool(.emojis) { pillImage("Icon-button-3", size: 54.5).offset(x: 1.4) }
            attachmentTool(.frames) {
                PhotoFrameView(frame: .cabinet, width: 16.2).rotationEffect(.degrees(-5.3))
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

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                HStack(spacing: 12) {
                    ForEach(ContentAlignment.allCases) { a in
                        Button { letter.contentAlignment = a } label: {
                            VStack(spacing: 6) {
                                Image(systemName: icon(for: a))
                                    .font(.title2)
                                Text(a.label).font(.caption)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                letter.contentAlignment == a
                                    ? Theme.Button.primary.opacity(0.15)
                                    : Theme.Background.default,
                                in: RoundedRectangle(cornerRadius: 12)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
                Spacer()
            }
            .navigationTitle("Alignment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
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
