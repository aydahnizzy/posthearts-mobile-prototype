import SwiftUI
import UIKit

/// Backdrop blur that is strongest at `edge` and eases to nothing at the
/// opposite one. iOS has no public variable-radius blur, so this
/// stacks blurs of increasing strength, each reaching less far across. A
/// single blur with a gradient mask would only cross-fade blurred and sharp
/// copies, which reads as a double image.
struct ProgressiveBlur: UIViewRepresentable {
    let edge: VerticalEdge

    func makeUIView(context: Context) -> ProgressiveBlurView { ProgressiveBlurView(edge: edge) }
    func updateUIView(_ view: ProgressiveBlurView, context: Context) {}
}

final class ProgressiveBlurView: UIView {
    /// `strength` is the fraction of the system blur; the mask is opaque up
    /// to `solid` and clear from `end` (fractions of the height).
    private struct Step {
        let strength: CGFloat
        let solid: CGFloat
        let end: CGFloat
    }

    private static let steps = [
        Step(strength: 0.06, solid: 0.75, end: 1.0),
        Step(strength: 0.12, solid: 0.68, end: 0.96),
        Step(strength: 0.25, solid: 0.55, end: 0.88),
        Step(strength: 0.50, solid: 0.35, end: 0.75),
        Step(strength: 1.00, solid: 0.10, end: 0.55),
    ]

    private var effectViews: [UIVisualEffectView] = []
    private var animators: [UIViewPropertyAnimator] = []
    private var foregroundObserver: NSObjectProtocol?

    init(edge: VerticalEdge) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        effectViews = Self.steps.map { step in
            let view = UIVisualEffectView()
            let mask = CAGradientLayer()
            mask.colors = [UIColor.black.cgColor, UIColor.black.cgColor, UIColor.clear.cgColor]
            mask.locations = [0, step.solid as NSNumber, step.end as NSNumber]
            mask.startPoint = CGPoint(x: 0.5, y: edge == .top ? 0 : 1)
            mask.endPoint = CGPoint(x: 0.5, y: edge == .top ? 1 : 0)
            view.layer.mask = mask
            addSubview(view)
            return view
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for view in effectViews {
            view.frame = bounds
            view.layer.mask?.frame = bounds
        }
        CATransaction.commit()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            // Next runloop: inside SwiftUI's insertion animation the partial
            // strengths are ignored and every step lands at full blur.
            DispatchQueue.main.async { [weak self] in
                guard let self, self.window != nil else { return }
                self.applyStrengths()
            }
            // Backgrounding completes paused animators, which would leave
            // every step at full strength.
            foregroundObserver = NotificationCenter.default.addObserver(
                forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.applyStrengths() }
            }
        } else {
            stopAnimators()
            if let foregroundObserver { NotificationCenter.default.removeObserver(foregroundObserver) }
            foregroundObserver = nil
        }
    }

    /// A paused animator holds a blur part-way to its full radius.
    private func applyStrengths() {
        stopAnimators()
        animators = zip(effectViews, Self.steps).map { view, step in
            view.effect = nil
            let animator = UIViewPropertyAnimator(duration: 1, curve: .linear) {
                view.effect = UIBlurEffect(style: .regular)
            }
            animator.pausesOnCompletion = true
            animator.fractionComplete = step.strength
            return animator
        }
        // Once drawn, stop there and the partial blurs stay. Left paused, they
        // would count as animations that never end.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.stopAnimators() }
    }

    /// Releasing a paused animator without stopping it raises an exception.
    private func stopAnimators() {
        animators.forEach { $0.stopAnimation(true) }
        animators = []
    }
}
