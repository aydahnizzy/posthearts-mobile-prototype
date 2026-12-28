import SwiftUI
import UIKit

extension View {
    /// Look of the buttons floating over a letter: white icon on black at 50%,
    /// with whatever is behind slightly blurred.
    func floatingButton(in shape: some Shape) -> some View {
        foregroundStyle(.white)
            .background {
                ZStack {
                    BackdropBlur()
                    Color.black.opacity(0.5)
                }
                .clipShape(shape)
            }
    }
}

/// Light 5pt blur of what's behind. The system materials blur far more and add
/// their own tint, so this holds one part-way in.
private struct BackdropBlur: UIViewRepresentable {
    func makeUIView(context: Context) -> BlurView { BlurView() }
    func updateUIView(_ view: BlurView, context: Context) {}

    final class BlurView: UIVisualEffectView {
        /// Fraction of the system blur that comes out at about 5pt.
        private static let strength: CGFloat = 0.2

        init() {
            super.init(effect: nil)
            isUserInteractionEnabled = false
            // At launch the first try comes before anything is drawn, and
            // doesn't stick.
            NotificationCenter.default.addObserver(
                self, selector: #selector(apply), name: UIApplication.didBecomeActiveNotification, object: nil
            )
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            // Next runloop: inside an insertion animation the partial strength
            // is ignored and the blur lands at full.
            DispatchQueue.main.async { [weak self] in
                self?.apply()
            }
        }

        @objc private func apply() {
            guard window != nil else { return }
            effect = nil
            let animator = UIViewPropertyAnimator(duration: 1, curve: .linear) { [weak self] in
                self?.effect = UIBlurEffect(style: .light)
            }
            animator.fractionComplete = Self.strength
            // Once that's on screen, stop there and the partial blur stays.
            // Left paused, it would count as an animation that never ends.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { animator.stopAnimation(true) }
        }
    }
}
