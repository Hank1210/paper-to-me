import SwiftUI
import ToMeKit

/// Wählt zwischen bisheriger Oberfläche und neuem Design.
struct RootView: View {
    let shell: ToMeShellState
    let zoom: PageZoom

    var body: some View {
        if shell.usesNewDesign {
            DesignView(shell: shell, zoom: zoom)
        } else {
            MainView().frame(minWidth: 760, minHeight: 560)
        }
    }
}
