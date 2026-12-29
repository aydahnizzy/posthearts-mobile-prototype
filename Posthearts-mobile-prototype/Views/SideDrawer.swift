import SwiftUI
import UIKit

/// Push-style drawer: the page slides right to uncover the menu beneath it,
/// leaving a dimmed strip of itself on screen. Open it with `isOpen` or a
/// swipe from the left edge; close it by tapping the strip or swiping left.
///
/// The drag offset lives here so following the finger doesn't re-evaluate
/// the page or the menu.
struct SideDrawer<Menu: View, Page: View>: View {
    @Binding var isOpen: Bool
    /// Slides the page all the way off, giving the menu the whole screen.
    var menuFillsScreen = false
    @ViewBuilder let menu: Menu
    @ViewBuilder let page: Page

    /// Page position while a finger is down; nil when at rest.
    @State private var dragX: CGFloat?
    @State private var dragStartX: CGFloat = 0
    @State private var swipeDisabled = false

    /// Width of the page left showing when the menu is open.
    private let peek: CGFloat = 60
    /// The same at every point of the slide. At rest it is hidden by the
    /// screen's own, rounder corners.
    private let cornerRadius: CGFloat = 34

    var body: some View {
        GeometryReader { geo in
            let menuWidth = geo.size.width - (menuFillsScreen ? 0 : peek)
            // Past the edge when filling, so the page's shadow is gone too.
            let openX = menuFillsScreen ? geo.size.width + 24 : menuWidth
            let x = dragX ?? (isOpen ? openX : 0)
            let progress = x / openX

            ZStack(alignment: .leading) {
                menu
                    .frame(width: menuWidth)
                    .modifier(MenuRise(progress: progress).ignoredByLayout())
                    .accessibilityHidden(!isOpen)

                page
                    .frame(width: geo.size.width)
                    .accessibilityHidden(isOpen)
                    .overlay { scrim(progress: progress) }
                    // The mask reaches under the status bar and home indicator,
                    // so the rounded corners sit at the screen's top and bottom
                    // edges instead of at the safe area's.
                    .mask {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .ignoresSafeArea()
                    }
                    .background {
                        pageShadow(progress: progress)
                            .ignoresSafeArea()
                    }
                    // The menu's keyboard shouldn't push the page up.
                    .ignoresSafeArea(.keyboard, edges: isOpen ? .bottom : [])
                    // Content swapped in mid-slide moves with the page instead of
                    // appearing at its final position.
                    .geometryGroup()
                    .offset(x: x)

                // On iOS 27 something in the editor still draws past the mask
                // at the top corner, so repaint what belongs outside the page's
                // rounded corners on top: the menu's color and the page's shadow.
                ZStack {
                    Rectangle().fill(Theme.Background.onCanvas)
                    pageShadow(progress: progress)
                }
                .mask {
                    CornerCutout(radius: cornerRadius)
                        .fill(style: FillStyle(eoFill: true))
                }
                .frame(width: geo.size.width)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .offset(x: x)
            }
            .gesture(
                DrawerPan(
                    isOpen: isOpen,
                    isEnabled: isOpen ? !menuFillsScreen : !swipeDisabled,
                    onBegan: { dragStartX = x },
                    onChanged: { dragX = min(max(dragStartX + $0, 0), openX) },
                    onEnded: { settle(velocity: $0, openX: openX) }
                )
            )
        }
        .background(Theme.Background.onCanvas, ignoresSafeAreaEdges: .all)
        .onPreferenceChange(DrawerSwipeDisabledKey.self) { swipeDisabled = $0 }
    }

    /// The page's shape in the menu's color, casting the page's shadow.
    private func pageShadow(progress: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Theme.Background.onCanvas)
            // Figma's blur of 10 is a SwiftUI radius of 5.
            .shadow(color: Color(hex: 0x2A2A2A, alpha: 0.2 * progress), radius: 5, x: -5)
    }

    @ViewBuilder
    private func scrim(progress: CGFloat) -> some View {
        Color.black
            .opacity(0.3 * progress)
            .ignoresSafeArea()
            .allowsHitTesting(false)

        if isOpen {
            Color.clear
                .contentShape(Rectangle())
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.smooth(duration: 0.35)) { isOpen = false }
                }
                .accessibilityLabel("Close menu")
                .accessibilityAddTraits(.isButton)
        }
    }

    /// Settles where the swipe was heading, carrying on at the finger's speed.
    private func settle(velocity: CGFloat, openX: CGFloat) {
        guard let x = dragX else { return }
        let opens = x + velocity * 0.15 > openX / 2
        let distance = (opens ? openX : 0) - x
        let relativeVelocity = abs(distance) > 1 ? min(max(velocity / distance, 0), 20) : 0
        withAnimation(.interpolatingSpring(duration: 0.35, bounce: 0, initialVelocity: relativeVelocity)) {
            isOpen = opens
            dragX = nil
        }
    }
}

/// A rectangle with its rounded version cut out of it, leaving only the bits
/// outside the corners. Filled with the even-odd rule.
private struct CornerCutout: Shape {
    var radius: CGFloat

    var animatableData: CGFloat {
        get { radius }
        set { radius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addPath(RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: rect))
        return path
    }
}

/// Scales the menu from 90% to full size as the page uncovers it, so it seems
/// to rise into place from underneath.
///
/// Used with `ignoredByLayout()`: a plain `scaleEffect` moves the menu off the
/// screen edges, so its search field would jump to inside the safe area.
private struct MenuRise: GeometryEffect {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let scale = 0.9 + 0.1 * progress
        // Anchored to the middle of the left edge.
        return ProjectionTransform(
            CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: 0, ty: size.height / 2 * (1 - scale))
        )
    }
}

/// Set by a page while it shows something an edge swipe shouldn't interrupt.
struct DrawerSwipeDisabledKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

/// Horizontal pan for the drawer. A UIKit recognizer because it can decline
/// vertical drags outright, leaving them to the menu's scroll view, and
/// cancels the row under the finger once a swipe begins.
private struct DrawerPan: UIGestureRecognizerRepresentable {
    let isOpen: Bool
    let isEnabled: Bool
    let onBegan: () -> Void
    let onChanged: (CGFloat) -> Void
    let onEnded: (CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        context.coordinator.isOpen = isOpen
        pan.isEnabled = isEnabled
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) {
        context.coordinator.isOpen = isOpen
        if pan.isEnabled != isEnabled { pan.isEnabled = isEnabled }
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        switch pan.state {
        case .began:
            onBegan()
        case .changed:
            onChanged(pan.translation(in: pan.view).x)
        case .ended, .cancelled:
            onEnded(pan.velocity(in: pan.view).x)
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var isOpen = false
        private let edgeWidth: CGFloat = 24

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            isOpen || touch.location(in: nil).x <= edgeWidth
        }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            guard abs(velocity.x) > abs(velocity.y) else { return false }
            return isOpen ? velocity.x < 0 : velocity.x > 0
        }

        /// Scrolling waits for this to decline, so the two never run together.
        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            other is UIPanGestureRecognizer
        }
    }
}
