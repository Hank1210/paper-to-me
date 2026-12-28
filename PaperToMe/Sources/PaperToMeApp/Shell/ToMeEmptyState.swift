import SwiftUI

/// Leerer Zustand: Symbol, Name und Claim der App, darunter eine Zeile Text und die Knöpfe.
struct ToMeEmptyState<Actions: View>: View {
    let icon: NSImage
    let name: String
    let claim: String
    let text: String
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 96, height: 96)
                    .accessibilityHidden(true)
                Text(verbatim: name).font(.title.weight(.semibold))
                Text(verbatim: claim).font(.title3).foregroundStyle(.secondary)
            }
            .padding(.bottom, 12)
            Text(text).font(.title3).multilineTextAlignment(.center)
            actions
        }
        .frame(maxWidth: .infinity)
    }
}
