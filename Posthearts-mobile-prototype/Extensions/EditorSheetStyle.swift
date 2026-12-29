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
                    .frame(width: 39, height: 4)
                    .padding(.top, 4)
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
                    .overlay(.black.opacity(0.55))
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
        .frame(height: 32)
        .overlay(alignment: .leading) {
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
                .glassEffect(.clear.interactive(), in: .circle)
                // Grow the tap target without moving the icon.
                .padding(6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(-6)
            .accessibilityLabel(iconLabel)
        }
        .padding(.horizontal, inset)
        .padding(.top, inset)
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
