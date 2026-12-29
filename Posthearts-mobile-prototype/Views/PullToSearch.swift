import SwiftUI

/// Tracks pulling the menu's list down past its top. Read only by `PullHandle`,
/// so following the finger doesn't re-evaluate the list.
@Observable
final class PullToSearch {
    /// Pull at which letting go opens search.
    static let threshold: CGFloat = 45

    /// How far the list is pulled past its top.
    private(set) var distance: CGFloat = 0
    /// False while the list bounces off the top by itself after a flick.
    private(set) var isPulling = false

    /// Sends the handle back up after opening search.
    func release() { distance = 0 }

    func scrolled(to distance: CGFloat) {
        guard !isReleased else { return }
        let wasArmed = self.distance >= Self.threshold
        self.distance = distance
        if isDragging, !wasArmed, distance >= Self.threshold { Haptics.impact() }
    }

    /// Returns true when the finger lifts with the list pulled far enough.
    func phaseChanged(from old: ScrollPhase, to new: ScrollPhase) -> Bool {
        isDragging = new == .interacting
        if isDragging {
            isPulling = true
            isReleased = false
        } else if !isReleased, new == .idle || distance == 0 {
            isPulling = false
        }
        guard old == .interacting, new != .interacting, distance >= Self.threshold else { return false }
        isReleased = true
        return true
    }

    @ObservationIgnored private var isDragging = false
    /// Search is opening: the handle holds still, whatever the list does,
    /// until the next touch.
    @ObservationIgnored private var isReleased = false
}

/// Bar under the menu's header that follows the pull and bends into a chevron,
/// reaching its full bend when letting go would open search.
struct PullHandle: View {
    let pull: PullToSearch

    var body: some View {
        let distance = pull.isPulling ? pull.distance : 0
        // Shows as a flat bar first, then bends.
        let bend = min(max((distance - 20) / (PullToSearch.threshold - 20), 0), 1)

        BendingBar(bend: bend)
            .stroke(style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            .foregroundStyle(Theme.Icon.secondary)
            .frame(width: 39, height: 4)
            .opacity(0.7 * min(distance / 20, 1))
            // Stays about midway between the header and the list.
            .offset(y: distance / 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// A flat line at 0; its middle dips into a shallow chevron at 1.
private struct BendingBar: Shape {
    var bend: CGFloat

    var animatableData: CGFloat {
        get { bend }
        set { bend = newValue }
    }

    func path(in rect: CGRect) -> Path {
        // Inset by the round caps.
        let line = rect.insetBy(dx: 2, dy: 0)
        var path = Path()
        path.move(to: CGPoint(x: line.minX, y: line.midY))
        // The tip is rounded over the middle 5pt.
        let dip = 2.5 * bend
        let shoulder = line.midY + dip * (1 - 2.5 / (line.width / 2))
        path.addLine(to: CGPoint(x: line.midX - 2.5, y: shoulder))
        path.addQuadCurve(
            to: CGPoint(x: line.midX + 2.5, y: shoulder),
            control: CGPoint(x: line.midX, y: line.midY + dip)
        )
        path.addLine(to: CGPoint(x: line.maxX, y: line.midY))
        return path
    }
}
