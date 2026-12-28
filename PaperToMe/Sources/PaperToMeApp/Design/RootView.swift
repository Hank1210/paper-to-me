import SwiftUI

/// Wählt zwischen bisheriger Oberfläche und neuem Design.
struct RootView: View {
    let shell: ToMeShellState

    var body: some View {
        if shell.usesNewDesign {
            DesignView(shell: shell)
        } else {
            MainView().frame(minWidth: 760, minHeight: 560)
        }
    }
}
