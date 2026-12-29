import SwiftUI

/// Asks for white status bar text, over a dark screen. The app reads it at
/// the root: SwiftUI has no direct status bar setting, so it switches the
/// window to dark while keeping the views themselves light.
struct LightStatusBarKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

extension View {
    /// White status bar text while `isOn`.
    func lightStatusBar(_ isOn: Bool) -> some View {
        preference(key: LightStatusBarKey.self, value: isOn)
    }
}
