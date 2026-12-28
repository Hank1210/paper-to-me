import DocKit
import ScanCore
import SwiftUI

/// Neues Design: füllt das gemeinsame Fenster-Gerüst mit den Inhalten von Paper to me.
struct DesignView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scan: ScanModel
    @Environment(\.openSettings) private var openSettings
    let shell: ToMeShellState
    let zoom: PageZoom
    @State private var confirmDiscard = false
    @State private var showLater = false

    var body: some View {
        ToMeWindow(state: shell, title: scan.windowTitle, subtitle: scan.windowSubtitle, badge: badge) {
            // Platzhalter, bis die Liste aus dem Ablageordner kommt.
            placeholder(loc("Zuletzt abgelegt", "Recently saved"), loc("Noch keine Dateien", "No files yet")).listStyle(.sidebar)
        } canvas: {
            DesignCanvas(zoom: zoom) { showLater = true }
        } inspector: {
            placeholder(loc("Optionen", "Options"), loc("Noch in der Mitte des Fensters", "Still in the middle of the window"))
        } status: {
            DesignStatus()
        } statusTools: {
            if scan.job != nil { ZoomControl(zoom: zoom) }
        }
        // Größe beim ersten Öffnen; danach merkt sich macOS die Größe des Fensters.
        .frame(idealWidth: ToMeTokens.defaultWindow.width, idealHeight: ToMeTokens.defaultWindow.height)
        .toolbar(id: shell.toolbarID) { toolbar }
        .discardDialog(isPresented: $confirmDiscard, scan: scan)
        .sheet(isPresented: $showLater) {
            LaterRecognitionView().environmentObject(model).environmentObject(scan)
        }
        .sheet(isPresented: $model.showSetupWizard) {
            SetupWizardView().environmentObject(model).interactiveDismissDisabled()
        }
        // Für die Menüeinträge: Sie gelten nur, solange dieses Fenster vorn ist.
        .focusedSceneObject(scan)
        .focusedSceneObject(model)
        // Beim Wechsel der Sprache alles neu aufbauen.
        .id(model.language)
    }

    private func placeholder(_ title: String, _ text: String) -> some View {
        List { Section(title) { Text(text).foregroundStyle(.secondary) } }
    }

    // MARK: Toolbar

    /// Anpassbar über „Symbolleiste anpassen …“. Fest ist die Hauptaktion: An ihr hängt ↩.
    @ToolbarContentBuilder private var toolbar: some CustomizableToolbarContent {
        ToolbarItem(id: "discard", placement: .navigation) {
            icon(loc("Verwerfen", "Discard"), "trash", help: loc("Diesen Scan verwerfen …", "Discard this scan …")) {
                confirmDiscard = true
            }
            .disabled(!scan.canDiscard)
        }
        ToolbarItem(id: "back", placement: .navigation) {
            icon(loc("Zurück zu den Seiten", "Back to Pages"), "arrow.uturn.backward",
                 help: loc("Zurück zu den Seiten; Text und Angaben werden danach neu erkannt",
                           "Back to the pages; text and details are recognised again afterwards")) { scan.backToPages() }
                .disabled(!scan.canGoBack)
        }
        ToolbarItem(id: "add", placement: .primaryAction) {
            icon(loc("Datei hinzufügen", "Add File"), "doc.badge.plus",
                 help: loc("PDF oder Bild hinzufügen (⌘O)", "Add a PDF or image (⌘O)")) { scan.chooseFiles() }
                .disabled(!scan.canAddFiles || !model.settings.hasScanner)
        }
        ToolbarItem(id: "settings", placement: .primaryAction) {
            icon(loc("Einstellungen", "Settings"), "gearshape", help: loc("Einstellungen (⌘,)", "Settings (⌘,)")) { openSettings() }
        }
        ToolbarItem(id: "inspector", placement: .primaryAction) {
            icon(loc("Inspektor", "Inspector"), "sidebar.trailing",
                 help: loc("Inspektor ein- oder ausblenden (⌥⌘I)", "Show or hide the inspector (⌥⌘I)")) {
                shell.showsInspector.toggle()
            }
        }
        ToolbarItem(id: "main", placement: .primaryAction) { mainAction }
            .customizationBehavior(.disabled)
    }

    /// In der Toolbar ist `title` auch die Beschriftung unter dem Symbol und im Anpassen-Fenster.
    private func icon(_ title: String, _ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: symbol) }.help(help)
    }

    /// Der einzige farbige Knopf im Fenster.
    private var mainAction: some View {
        let step = scan.step
        return Button(step.title) {
            let editing = NSApp.keyWindow?.firstResponder is NSText
            if ScanStep.accepts(NSApp.currentEvent, editing: editing) { scan.perform(step) }
        }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.return, modifiers: [])
        .help(step.help)
        .disabled(scan.isScanning || !model.settings.hasScanner)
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

/// Zoom, Seitenleiste und Inspektor im Menü „Darstellung“. Ohne neues Design leer.
struct ShellCommands: View {
    let shell: ToMeShellState
    let zoom: PageZoom

    var body: some View {
        if shell.usesNewDesign {
            Button(loc("Vorschauen vergrößern", "Zoom In")) { zoom.zoomIn() }
                .keyboardShortcut("+")
                .disabled(!zoom.canZoomIn)
            Button(loc("Vorschauen verkleinern", "Zoom Out")) { zoom.zoomOut() }
                .keyboardShortcut("-")
                .disabled(!zoom.canZoomOut)
            Divider()
            Button(shell.showsSidebar ? loc("Seitenleiste ausblenden", "Hide Sidebar")
                                      : loc("Seitenleiste einblenden", "Show Sidebar")) { shell.showsSidebar.toggle() }
                .keyboardShortcut("s", modifiers: [.command, .control])
            Button(shell.showsInspector ? loc("Inspektor ausblenden", "Hide Inspector")
                                        : loc("Inspektor einblenden", "Show Inspector")) { shell.showsInspector.toggle() }
                .keyboardShortcut("i", modifiers: [.command, .option])
            Divider()
            Button(loc("Symbolleiste anpassen …", "Customize Toolbar…")) {
                NSApp.sendAction(#selector(NSWindow.runToolbarCustomizationPalette(_:)), to: nil, from: nil)
            }
        }
    }
}

/// Der Ablauf im Menü „Ablage“. Ohne neues Design leer. Die Einträge gelten nur, wenn das Hauptfenster vorn ist und keine
/// Rückfrage offen steht: Sonst ließe sich hinter „Diesen Scan verwerfen?“ noch ablegen.
struct ScanCommands: View {
    let shell: ToMeShellState
    @FocusedObject private var scan: ScanModel?
    @FocusedObject private var model: AppModel?

    var body: some View {
        if shell.usesNewDesign {
            Button(loc("Neuer Scan", "New Scan")) { run { $0.startNew() } }
                .keyboardShortcut("n")
                .disabled(!ready || scan?.step != .startNew)
            Button(loc("Datei hinzufügen …", "Add File…")) { run { $0.chooseFiles() } }
                .keyboardShortcut("o")
                .disabled(!ready || scan?.canAddFiles != true)
            Divider()
            Button(loc("Ablegen", "Save")) { run { $0.fileDocuments() } }
                .keyboardShortcut("s")
                .disabled(!ready || scan?.job?.state != .ready)
        }
    }

    private var ready: Bool { scan?.isScanning == false && model?.settings.hasScanner == true }

    private func run(_ action: (ScanModel) -> Void) {
        guard let scan, let window = NSApp.keyWindow, window.sheetParent == nil, window.attachedSheet == nil else { return }
        action(scan)
    }
}
