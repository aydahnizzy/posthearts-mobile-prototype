import SwiftUI

/// Upright text size slider, grown out of the size button while choosing a
/// size. Largest at the top. The knob follows the finger and the letter
/// resizes a step at a time.
struct FontSizeSlider: View {
    @Bindable var letter: Letter
    /// How far the finger has pulled past either end, after rubber-banding:
    /// negative above the top, positive below the bottom. The capsule
    /// stretches by this much.
    @Binding var overdrag: CGFloat
    /// Knob center while dragging, from the capsule's top. Nil at rest, when
    /// it sits on the current step. Shared so the size can show beside it.
    @Binding var dragY: CGFloat?

    static let steps = 1...5
    static let width: CGFloat = 48
    /// Ends level with the open tool column it replaces: five 48pt tools and
    /// the 32pt chevron with 4pt gaps (292), less the done button and the
    /// 12pt gap above the slider.
    static let height: CGFloat = 5 * 48 + 32 + 5 * 4 - 48 - 12

    private let knob: CGFloat = 32
    /// Track inset from the capsule's edges.
    private let trackInset: CGFloat = 15

    /// Most the capsule stretches however far the finger goes.
    private let overdragLimit: CGFloat = 24

    /// Gives less the further it's pulled, and never passes the limit.
    private func rubberBand(_ distance: CGFloat) -> CGFloat {
        let d = abs(distance)
        let band = overdragLimit * (1 - 1 / (d / overdragLimit * 0.55 + 1))
        return distance < 0 ? -band : band
    }

    /// At either end the knob sits as far from the capsule's end as from its
    /// sides, so the gap is even all round.
    private var knobInset: CGFloat { (Self.width - knob) / 2 }
    private var minY: CGFloat { knobInset + knob / 2 }
    private var maxY: CGFloat { Self.height - knobInset - knob / 2 }

    func y(for step: Int) -> CGFloat {
        let lo = Self.steps.lowerBound, hi = Self.steps.upperBound
        let t = CGFloat(step - lo) / CGFloat(hi - lo)
        return maxY - t * (maxY - minY)
    }

    /// Where a knob at `restY` draws while the capsule is stretched. Pulled
    /// down, the bottom grows and the knob goes with it. Pulled up, the
    /// capsule grows upward from its top, so the knob keeps its distance to it.
    static func stretchedY(_ restY: CGFloat, overdrag: CGFloat) -> CGFloat {
        restY + max(overdrag, 0)
    }

    /// The capsule's top on screen when not stretched. The drag is measured
    /// from here, so stretching doesn't move what the finger is measured against.
    @State private var restTop: CGFloat = 0

    private func step(at y: CGFloat) -> Int {
        let lo = Self.steps.lowerBound, hi = Self.steps.upperBound
        let t = (maxY - min(max(y, minY), maxY)) / (maxY - minY)
        return lo + Int((t * CGFloat(hi - lo)).rounded())
    }

    var body: some View {
        ZStack(alignment: .top) {
            Capsule()
                .fill(.white.opacity(0.5))
                .frame(width: 18, height: Self.height + abs(overdrag) - 2 * trackInset)
                .padding(.top, trackInset)

            Circle()
                .fill(.white)
                .frame(width: knob, height: knob)
                .shadow(color: Color(hex: 0x595959, alpha: 0.5), radius: 4, y: 2)
                .offset(y: Self.stretchedY(dragY ?? y(for: letter.fontSizeStep), overdrag: overdrag) - knob / 2)
        }
        .frame(width: Self.width, height: Self.height + abs(overdrag), alignment: .top)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { top in
            if overdrag == 0 && dragY == nil { restTop = top }
        }
        // The frosted capsule comes from the size button it grows out of.
        .contentShape(.capsule)
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .global)
                .onChanged { value in
                    let finger = value.location.y - restTop
                    let y = min(max(finger, minY), maxY)
                    dragY = y
                    overdrag = rubberBand(finger - y)
                    let s = step(at: y)
                    if s != letter.fontSizeStep { letter.fontSizeStep = s }
                }
                .onEnded { _ in
                    withAnimation(.smooth(duration: 0.2)) { dragY = nil }
                    withAnimation(.spring(duration: 0.35, bounce: 0.4)) { overdrag = 0 }
                }
        )
        .sensoryFeedback(.selection, trigger: letter.fontSizeStep)
        .accessibilityElement()
        .accessibilityLabel("Text size")
        .accessibilityValue("\(letter.fontSizeStep)x")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: letter.fontSizeStep = min(letter.fontSizeStep + 1, Self.steps.upperBound)
            case .decrement: letter.fontSizeStep = max(letter.fontSizeStep - 1, Self.steps.lowerBound)
            @unknown default: break
            }
        }
    }
}
