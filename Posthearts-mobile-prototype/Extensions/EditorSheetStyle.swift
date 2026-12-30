import SwiftUI

extension View {
    /// The editor's sheet look: dark frosted glass, full width, a white grabber
    /// and the letter still usable behind it. Set detents separately.
    func editorSheetStyle(showsGrabber: Bool = true) -> some View {
        fullWidthSheet()
            .overlay(alignment: .top) {
                // The system indicator follows the app's light mode and shows black.
                Capsule()
                    .fill(.white.opacity(0.7))
                    .frame(width: 28, height: 4)
                    .padding(.top, 8)
                    .opacity(showsGrabber ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .environment(\.colorScheme, .dark)
            .presentationDragIndicator(.hidden)
            // No custom corner radius: the system matches the bottom corners to the
            // device's own.
            .presentationBackgroundInteraction(.enabled)
            .presentationBackground {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(.black.opacity(0.6))
                    // Shrinking resizes this ahead of the sheet; the extra depth
                    // keeps the bottom covered until the sheet catches up.
                    .padding(.bottom, -500)
                    .environment(\.colorScheme, .dark)
            }
    }
}

/// Title row of an editor sheet, with a round glass button on the left.
struct EditorSheetHeader: View {
    let title: String
    var icon: String = "IconCrossMedium"
    var iconLabel: String = "Close"
    /// Without the button, the row is just the title's height.
    var showsButton: Bool = true
    var inset: CGFloat = 20
    let action: () -> Void

    var body: some View {
        ZStack {
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .tracking(0.1)
                .foregroundStyle(.white)
                .id(title)
                .transition(.blurReplace)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity)
        .frame(height: showsButton ? 32 : 22)
        .overlay(alignment: .leading) {
            if showsButton { button }
        }
        .padding(.horizontal, inset)
        .padding(.top, inset)
    }

    private var button: some View {
            Button(action: action) {
                ZStack {
                    Image(icon)
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 20, height: 20)
                        .id(icon)
                        .transition(.blurReplace)
                }
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(.white.opacity(0.1), in: .circle)
                // Frosted: a blur under regular (not clear) glass.
                .background(.ultraThinMaterial, in: .circle)
                .glassEffect(.regular.interactive(), in: .circle)
                // Grow the tap target without moving the icon.
                .padding(6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(-6)
            .accessibilityLabel(iconLabel)
    }
}

/// Search field on the editor's dark sheets: white text on a faint white
/// capsule, over a light 5pt blur of what's behind.
struct SheetSearchField: View {
    @Binding var query: String
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 8) {
            Image("IconMagnifyingGlass")
                .renderingMode(.template)
                .resizable()
                .frame(width: 16, height: 16)
                .accessibilityHidden(true)
            TextField("Search", text: $query, prompt: Text("Search...").foregroundStyle(.white))
                .font(.system(size: 15))
                .tracking(0.1)
                .focused(isFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image("IconCrossMedium")
                        .renderingMode(.template)
                        .resizable()
                        .frame(width: 16, height: 16)
                        .opacity(0.5)
                        // Grow the tap target to the field's height.
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, -12)
                .accessibilityLabel("Clear search")
            }
        }
        .foregroundStyle(.white)
        .tint(.white)
        .padding(.horizontal, 12)
        .frame(height: 40)
        .background {
            ZStack {
                BackdropBlur()
                Color.white.opacity(0.1)
            }
            .clipShape(.capsule)
        }
        .contentShape(Capsule())
        .onTapGesture { isFocused.wrappedValue = true }
    }
}

/// Title of the editor's library sheets, 32pt down. There's no close button:
/// the sheet is dragged down to close.
struct EditorSheetTitle: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 15, weight: .medium))
            .tracking(0.1)
            .foregroundStyle(.white)
            .frame(height: 22)
            .frame(maxWidth: .infinity)
            .padding(.top, 32)
            .accessibilityAddTraits(.isHeader)
    }
}

extension PresentationDetent {
    /// Nearly full height, over the editor's top buttons. Not `.large`, which
    /// shrinks the editor behind into a card.
    static let editorFull = PresentationDetent.custom(EditorFullDetent.self)
}

private struct EditorFullDetent: CustomPresentationDetent {
    static func height(in context: Context) -> CGFloat? {
        // Within about 20pt of full height, the system puts an opaque grey
        // backing under the sheet and the blur stops showing the letter.
        context.maxDetentValue - 30
    }
}
