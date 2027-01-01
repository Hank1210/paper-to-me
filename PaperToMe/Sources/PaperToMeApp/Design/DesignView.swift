import DocKit
import ScanCore
import SwiftUI
import ToMeKit

/// Neues Design: füllt das gemeinsame Fenster-Gerüst mit den Inhalten von Paper to me.
struct DesignView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scan: ScanModel
    @Environment(\.openSettings) private var openSettings
    let shell: ToMeShellState
    let zoom: PageZoom
    @State private var confirmDiscard = false
    @State private var showLater = false
    /// Erste Seite des gewählten Dokuments: Sie bleibt gleich, wenn sich beim Trennen und Verbinden die Nummern ändern.
    @State private var selectedPage: Int?

    var body: some View {
        ToMeWindow(state: shell, title: scan.windowTitle, subtitle: scan.windowSubtitle, badge: badge) {
            DesignSidebar { showLater = true }.listStyle(.sidebar)
        } canvas: {
            DesignCanvas(zoom: zoom, selected: selected, select: { document in
                selectedPage = document.firstPage
                // Wer ein Dokument anklickt, will seine Angaben sehen.
                shell.showsInspector = true
            })
        } inspector: {
            DesignInspector(selected: selected)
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
            LaterRecognitionView(newDesign: true).environmentObject(model).environmentObject(scan)
        }
        .sheet(isPresented: $model.showSetupWizard) {
            SetupWizardView().environmentObject(model).interactiveDismissDisabled()
        }
        // Für die Menüeinträge: Sie gelten nur, solange dieses Fenster vorn ist.
        .focusedSceneObject(scan)
        .focusedSceneObject(model)
        // Ein neuer Scan beginnt wieder beim ersten Dokument.
        .onChange(of: scan.job?.id) { selectedPage = nil }
        // Die Seitenleiste zeigt den Stand im Ordner: nach dem Ablegen (auch wenn es nur zum Teil klappt), nach einem anderen
        // Ordner und nach Änderungen im Finder.
        .onChange(of: scan.isScanning) { if !scan.isScanning { scan.refreshLaterScans() } }
        .onChange(of: model.storageFolder) { scan.refreshLaterScans() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            // Während „Später erkennen“ offen ist, bleibt dessen Liste stehen.
            if !showLater { scan.refreshLaterScans() }
        }
        // Beim Wechsel der Sprache alles neu aufbauen.
        .id(model.language)
    }

    private var selected: Int? { scan.documentIndex(forPage: selectedPage) }

    // MARK: Toolbar

    /// Nur Werkzeuge, anpassbar über „Symbolleiste anpassen …“. Die Hauptaktion steht in der `ActionBar`: Hier oben ging
    /// sie unter.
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
    }

    /// In der Toolbar ist `title` auch die Beschriftung unter dem Symbol und im Anpassen-Fenster.
    private func icon(_ title: String, _ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: symbol) }.help(help)
    }

    /// Womit der nächste Scan erkannt wird. Steht immer im Fenster, auch bei ausgeblendetem Inspektor.
    private var badge: ToMeBadge {
        let action = { shell.showsInspector = true }
        switch scan.effectiveMode {
        case .off:
            return ToMeBadge(title: loc("Lokal", "Local"), symbol: "lock",
                             help: loc("Die Scans bleiben auf diesem Mac. Nichts wird an Anthropic gesendet.",
                                       "The scans stay on this Mac. Nothing is sent to Anthropic."), action: action)
        case .local:
            return ToMeBadge(title: loc("Lokal, Apple-Modell", "Local, Apple model"), symbol: "cpu",
                             help: loc("Die Erkennung läuft auf diesem Mac. Nichts wird gesendet.",
                                       "Recognition runs on this Mac. Nothing is sent."), action: action)
        case .claude:
            return ToMeBadge(title: loc("Claude, sendet an Anthropic", "Claude, sends to Anthropic"), symbol: "icloud.and.arrow.up",
                             help: loc("Die gescannten Seiten werden zur Erkennung an Anthropic (Claude) gesendet.",
                                       "The scanned pages are sent to Anthropic (Claude) for recognition."), action: action)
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
