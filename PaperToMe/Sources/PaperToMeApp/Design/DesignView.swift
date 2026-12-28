import DocKit
import ScanCore
import SwiftUI

/// Neues Design: füllt das gemeinsame Fenster-Gerüst mit den Inhalten von Paper to me.
struct DesignView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scan: ScanModel
    let shell: ToMeShellState

    var body: some View {
        ToMeWindow(state: shell, title: "Paper to me", subtitle: "", badge: badge) {
            // Platzhalter, bis die Liste aus dem Ablageordner kommt.
            placeholder(loc("Zuletzt abgelegt", "Recently saved"), loc("Noch keine Dateien", "No files yet")).listStyle(.sidebar)
        } canvas: {
            // Vorläufig die bisherige Oberfläche. Sie ist höher als die Arbeitsfläche und schöbe sonst die Statusleiste hinaus.
            GeometryReader { area in
                ScrollView { MainView().frame(minHeight: area.size.height) }
            }
        } inspector: {
            placeholder(loc("Optionen", "Options"), loc("Noch in der Mitte des Fensters", "Still in the middle of the window"))
        } status: {
            EmptyView()
        } statusTools: {
            EmptyView()
        }
        // Größe beim ersten Öffnen; danach merkt sich macOS die Größe des Fensters.
        .frame(idealWidth: ToMeTokens.defaultWindow.width, idealHeight: ToMeTokens.defaultWindow.height)
        .toolbar(id: shell.toolbarID) {
            ToolbarItem(id: "inspector", placement: .primaryAction) {
                Button { shell.showsInspector.toggle() } label: {
                    Label(loc("Inspektor", "Inspector"), systemImage: "sidebar.trailing")
                }
                .help(loc("Inspektor ein- oder ausblenden (⌥⌘I)", "Show or hide the inspector (⌥⌘I)"))
            }
        }
        // Beim Wechsel der Sprache alles neu aufbauen.
        .id(model.language)
    }

    private func placeholder(_ title: String, _ text: String) -> some View {
        List { Section(title) { Text(text).foregroundStyle(.secondary) } }
    }

    /// Womit der nächste Scan erkannt wird. Steht immer im Fenster, auch bei ausgeblendetem Inspektor.
    private var badge: ToMeBadge {
        switch scan.effectiveMode {
        case .off:
            return ToMeBadge(title: loc("Lokal", "Local"), symbol: "lock",
                             help: loc("Die Scans bleiben auf diesem Mac. Nichts wird an Anthropic gesendet.",
                                       "The scans stay on this Mac. Nothing is sent to Anthropic."))
        case .local:
            return ToMeBadge(title: loc("Lokal, Apple-Modell", "Local, Apple model"), symbol: "cpu",
                             help: loc("Die Erkennung läuft auf diesem Mac. Nichts wird gesendet.",
                                       "Recognition runs on this Mac. Nothing is sent."))
        case .claude:
            return ToMeBadge(title: loc("Claude, sendet an Anthropic", "Claude, sends to Anthropic"), symbol: "icloud.and.arrow.up",
                             help: loc("Die gescannten Seiten werden zur Erkennung an Anthropic (Claude) gesendet.",
                                       "The scanned pages are sent to Anthropic (Claude) for recognition."))
        }
    }
}

/// Seitenleiste und Inspektor im Menü „Darstellung“. Ohne neues Design leer.
struct ShellCommands: View {
    let shell: ToMeShellState

    var body: some View {
        if shell.usesNewDesign {
            Button(shell.showsSidebar ? loc("Seitenleiste ausblenden", "Hide Sidebar")
                                      : loc("Seitenleiste einblenden", "Show Sidebar")) { shell.showsSidebar.toggle() }
                .keyboardShortcut("s", modifiers: [.command, .control])
            Button(shell.showsInspector ? loc("Inspektor ausblenden", "Hide Inspector")
                                        : loc("Inspektor einblenden", "Show Inspector")) { shell.showsInspector.toggle() }
                .keyboardShortcut("i", modifiers: [.command, .option])
        }
    }
}
