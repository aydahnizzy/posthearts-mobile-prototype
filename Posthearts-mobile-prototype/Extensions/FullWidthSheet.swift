import SwiftUI

extension View {
    /// Makes the sheet holding this view reach the screen's sides and bottom.
    ///
    /// iOS 26 floats partial-height sheets by laying them out at full width,
    /// then scaling them down a little. There's no setting for that, so this
    /// takes the scale back off. If a future iOS builds sheets differently
    /// this does nothing, and the sheet keeps the system's gap.
    func fullWidthSheet() -> some View {
        background { FullWidthSheetHelper().accessibilityHidden(true) }
    }
}

private struct FullWidthSheetHelper: UIViewRepresentable {
    func makeUIView(context: Context) -> HelperView { HelperView() }
    func updateUIView(_ view: HelperView, context: Context) {}

    final class HelperView: UIView {
        private weak var sheet: UIView?
        private var observation: NSKeyValueObservation?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { attach() }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            attach()
        }

        /// The sheet is the child of the window's full-screen container that
        /// this view lives in.
        private func attach() {
            guard sheet == nil, let window else { return }
            var view: UIView = self
            while let container = view.superview {
                if container.superview === window,
                   container.bounds.size == window.bounds.size, view.bounds.size != window.bounds.size {
                    sheet = view
                    // Fires inside the system's own animations, including the
                    // opening zoom, so they head straight for the full width.
                    observation = view.observe(\.transform) { [weak self] _, _ in
                        MainActor.assumeIsolated { self?.removeFloatingScale() }
                    }
                    removeFloatingScale()
                    return
                }
                view = container
            }
        }

        private func removeFloatingScale() {
            guard let sheet else { return }
            let current = sheet.transform
            // Only the slight floating scale, not anything larger.
            guard current.a > 0.9, current.a < 1, current.b == 0 else { return }
            // Growing to full size adds the same gap at the bottom as at the
            // sides. Keeping the rest of the offset lets drags work as usual.
            let size = sheet.bounds.size
            let shift = (1 - current.a) * (size.width - size.height) / 2
            sheet.transform = CGAffineTransform(translationX: current.tx, y: current.ty + shift)
        }
    }
}
