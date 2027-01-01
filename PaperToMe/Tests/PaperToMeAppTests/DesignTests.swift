import AppKit
import DocKit
import ScanCore
import SwiftUI
import ToMeKit
import XCTest
@testable import PaperToMeApp

/// Das neue Fenster-Gerüst: Schalter, Sprache, gemerkte Bereiche und Vorschaubilder. Alles läuft in einem vorübergehenden
/// Ordner; echte Scans, Einstellungen und der Schlüsselbund bleiben unberührt.
@MainActor
final class DesignTests: XCTestCase {
    private let suite = "PaperToMeDesignTests"
    private var defaults: UserDefaults!
    private var folder: URL!
    private var before = AppLanguage.en

    override func setUp() async throws {
        before = Localization.current
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("PaperDesignTest-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
        Localization.current = before
        try FileManager.default.removeItem(at: folder)
    }

    // MARK: Schalter und Sprache

    func testNewDesignIsOnByDefault() {
        let shell = ToMeShellState(defaults: defaults)
        XCTAssertTrue(shell.usesNewDesign)
        XCTAssertTrue(shell.showsSidebar)
        XCTAssertTrue(shell.showsInspector)
    }

    func testLaunchArgumentSwitchesDesign() {
        // Startparameter kommen als Text an.
        defaults.set("YES", forKey: "toMeNewDesign")
        XCTAssertTrue(ToMeShellState(defaults: defaults).usesNewDesign)
        defaults.set("NO", forKey: "toMeNewDesign")
        XCTAssertFalse(ToMeShellState(defaults: defaults).usesNewDesign)
    }

    func testRemembersChoices() {
        let shell = ToMeShellState(defaults: defaults)
        shell.usesNewDesign = false
        shell.showsSidebar = false
        shell.showsInspector = false
        let next = ToMeShellState(defaults: defaults)
        XCTAssertFalse(next.usesNewDesign)
        XCTAssertFalse(next.showsSidebar)
        XCTAssertFalse(next.showsInspector)
    }

    /// Ein später eingetragener Schlüssel darf nicht von selbst auf Claude umschalten.
    func testAddingAKeyNeverSwitchesToClaude() {
        let settings = AppSettings(defaults: defaults)
        settings.chooseInitialRecognitionMode(hasAPIKey: false, localStatus: .needsMacOS27)
        XCTAssertEqual(settings.recognitionMode, .off)
        settings.setupCompleted = true
        settings.chooseInitialRecognitionMode(hasAPIKey: true, localStatus: .available)
        XCTAssertEqual(settings.recognitionMode, .off)
    }

    func testExistingClaudeUsersKeepClaude() {
        let settings = AppSettings(defaults: defaults)
        settings.setupCompleted = true
        settings.chooseInitialRecognitionMode(hasAPIKey: true, localStatus: .available)
        XCTAssertEqual(settings.recognitionMode, .claude)
    }

    func testLanguageAppliesAtOnceAndAfterRestart() {
        let model = AppModel(settings: AppSettings(defaults: defaults), keychain: keychain)
        XCTAssertNil(model.languageChoice)
        for language in AppLanguage.allCases {
            model.languageChoice = language
            XCTAssertEqual(model.language, language)
            XCTAssertEqual(ownAppleLanguages, [language.rawValue])
            Localization.current = language == .en ? .de : .en
            XCTAssertEqual(AppModel(settings: AppSettings(defaults: defaults), keychain: keychain).language, language)
        }
        model.languageChoice = nil
        XCTAssertNil(ownAppleLanguages)
        XCTAssertNil(LanguageStore(defaults: defaults).choice)
    }

    /// Frühere Versionen schrieben die Sprache des ersten Starts fest. Der Eintrag verschwindet genau einmal: Danach
    /// kann er aus den Systemeinstellungen stammen.
    func testRemovesTheOldLanguageEntryOnce() {
        defaults.set(["fr"], forKey: "AppleLanguages")
        LanguageStore(defaults: defaults).start()
        XCTAssertNil(ownAppleLanguages)
        defaults.set(["fr"], forKey: "AppleLanguages")
        LanguageStore(defaults: defaults).start()
        XCTAssertEqual(ownAppleLanguages, ["fr"])
        XCTAssertEqual(Localization.current, .en)
    }

    func testKeepsAnEarlierLanguageChoice() {
        defaults.set("de", forKey: "language")
        defaults.set(["de"], forKey: "AppleLanguages")
        LanguageStore(defaults: defaults).start()
        XCTAssertEqual(ownAppleLanguages, ["de"])
        XCTAssertEqual(Localization.current, .de)
    }

    // MARK: Toolbar

    /// Der ganze Ablauf nur über die Hauptaktion, mit dem Test-Scanner und ohne Inhaltserkennung.
    func testMainActionLeadsThroughTheScan() async throws {
        try requireTextRecognition()
        let (model, scan) = try makeModels(.de, .empty)
        scan.recognitionMode = .off
        scan.source = .platen
        XCTAssertEqual(scan.windowTitle, "Paper to me")
        XCTAssertEqual(scan.windowSubtitle, "")
        for (step, next) in [(ScanStep.scan, ScanStep.finish), (.finish, .file(0)), (.file(0), .startNew), (.startNew, .scan)] {
            XCTAssertEqual(scan.step, step)
            scan.perform(step)
            for _ in 0..<600 where scan.isScanning { try await Task.sleep(for: .milliseconds(50)) }
            XCTAssertFalse(scan.isScanning)
            XCTAssertEqual(scan.step, next, scan.notice ?? "")
            if next == .finish {
                XCTAssertTrue(scan.windowTitle.hasPrefix("Scan vom "), scan.windowTitle)
                XCTAssertEqual(scan.windowSubtitle, "1 Seite")
            }
        }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: model.storageFolder.path)
            .filter { $0.hasSuffix(".pdf") }.count, 1)
    }

    func testStepsAndTitlesFollowTheScan() throws {
        let (_, pages) = try makeModels(.en, .pages)
        XCTAssertEqual(pages.step, .finish)
        XCTAssertEqual(pages.windowTitle, "Scan from Sep 21, 2026")
        XCTAssertEqual(pages.windowSubtitle, "3 pages, 1 set aside")
        XCTAssertTrue(pages.canDiscard)
        XCTAssertFalse(pages.canGoBack)
        let (_, result) = try makeModels(.de, .result)
        XCTAssertEqual(result.step.title, "Alle 2 ablegen")
        XCTAssertEqual(result.windowTitle, "Scan vom 21.9.2026")
        XCTAssertEqual(result.windowSubtitle, "2 Dokumente")
        XCTAssertTrue(result.canGoBack)
        result.backToPages()
        XCTAssertEqual(result.step, .finish)
    }

    /// Gehaltenes ↩ und ↩ in einem Eingabefeld dürfen nichts auslösen, vor allem nichts ablegen.
    func testReturnKeyIsGuarded() throws {
        XCTAssertTrue(ScanStep.accepts(nil, editing: true))
        XCTAssertTrue(ScanStep.accepts(try returnKey(), editing: false))
        XCTAssertFalse(ScanStep.accepts(try returnKey(), editing: true))
        XCTAssertFalse(ScanStep.accepts(try returnKey(isRepeat: true), editing: false))
    }

    /// ↩ kommt bei der Hauptaktion an; die Werkzeuge stehen in der Toolbar.
    func testReturnKeyRunsTheMainAction() async throws {
        let (model, scan) = try makeModels(.de, .result)
        scan.backToPages()
        scan.recognitionMode = .off
        _ = try await render(root(model, scan, makeShell()), .aqua, ToMeTokens.defaultWindow) { window in
            let identifiers = window.toolbar?.items.map(\.itemIdentifier.rawValue) ?? []
            for name in ["discard", "back", "add", "settings", "inspector"] {
                XCTAssertTrue(identifiers.contains(name), "\(name) fehlt in \(identifiers)")
            }
            XCTAssertTrue(window.performKeyEquivalent(with: try returnKey()))
        }
        XCTAssertEqual(scan.job?.state, .scanned)
        for _ in 0..<600 where scan.isScanning { try await Task.sleep(for: .milliseconds(50)) }
    }

    // MARK: Arbeitsfläche

    func testZoomMovesInStepsAndIsRemembered() {
        let zoom = PageZoom(defaults: defaults)
        XCTAssertEqual(zoom.scale, 1)
        zoom.zoomOut()
        XCTAssertEqual(zoom.scale, 0.75)
        XCTAssertFalse(zoom.canZoomOut)
        for _ in 0..<9 { zoom.zoomIn() }
        XCTAssertEqual(zoom.scale, 3)
        XCTAssertFalse(zoom.canZoomIn)
        XCTAssertEqual(PageZoom(defaults: defaults).scale, 3)
        defaults.set(1.23, forKey: "previewZoom")
        XCTAssertEqual(PageZoom(defaults: defaults).scale, 1)
    }

    /// Die übrigen Zustände der Arbeitsfläche als Bild, im kleinsten Fenster.
    func testRendersCanvasStates() async throws {
        func picture(_ name: String, _ model: AppModel, _ scan: ScanModel) async throws {
            try save(await render(root(model, scan, makeShell()), .aqua, ToMeTokens.minimumWindow) { window in
                let split = try XCTUnwrap(Self.splitView(in: window.contentView))
                XCTAssertEqual(split.convert(split.bounds, to: nil), window.contentView?.frame, name)
            }, "canvas-\(name)")
        }
        let (model, scan) = try makeModels(.de, .pages)
        scan.source = .feeder
        let job = try XCTUnwrap(scan.job)
        try scan.store.update(job.id) { $0.lastFeederPass = FeederPass(start: 0, count: 4) }
        let again = ScanModel(app: model, store: scan.store, supportFolder: folder)
        again.resumeOpenJob()
        again.offerFolderChoice = true
        XCTAssertNotNil(again.frontsAwaitingBacks)
        try await picture("backs-notice", model, again)
        again.notice = nil
        again.offerFolderChoice = false
        PageZoom(defaults: defaults).zoomIn()
        PageZoom(defaults: defaults).zoomIn()
        try await picture("zoomed", model, again)
        defaults.removeObject(forKey: "previewZoom")

        let (other, flow) = try makeModels(.de, .empty)
        flow.recognitionMode = .off
        flow.source = .feeder
        flow.scan()
        try await picture("scanning", other, flow)
        XCTAssertTrue(flow.isScanning)
        for _ in 0..<1200 where flow.isScanning { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertEqual(flow.step, .finish)

        let (unset, none) = try makeModels(.de, .empty)
        unset.settings.useTestScanner = false
        try await picture("no-scanner", unset, none)

        // Ab hier wird Text erkannt; alle anderen Zustände sind schon geprüft.
        try requireTextRecognition()
        for step in [ScanStep.finish, .file(0)] {
            flow.perform(step)
            for _ in 0..<1200 where flow.isScanning { try await Task.sleep(for: .milliseconds(50)) }
        }
        XCTAssertEqual(flow.step, .startNew, flow.notice ?? "")
        try await picture("filed", other, flow)
    }

    // MARK: Inspektor

    /// Die Auswahl hängt an der ersten Seite und bleibt beim Trennen und Verbinden auf dem richtigen Dokument.
    func testSelectionFollowsSplitAndMerge() throws {
        let (_, scan) = try makeModels(.de, .result)
        scan.recognitionMode = .off
        XCTAssertEqual(scan.documentIndex(forPage: nil), 0)
        XCTAssertEqual(scan.documentIndex(forPage: 3), 1)
        scan.splitDocument(atPage: 2)
        XCTAssertEqual(scan.proposals.count, 3)
        XCTAssertEqual(scan.documentIndex(forPage: 3), 2)
        XCTAssertEqual(scan.documentIndex(forPage: 1), 0)
        scan.mergeDocument(1, with: 2)
        XCTAssertEqual(scan.proposals.count, 2)
        XCTAssertEqual(scan.documentIndex(forPage: 3), 1)
        XCTAssertEqual(scan.documentIndex(forPage: 99), 0)
        scan.backToPages()
        XCTAssertNil(scan.documentIndex(forPage: 1))
    }

    /// Der ganze Inspektor in der schmalsten Breite.
    func testRendersInspector() async throws {
        for language in AppLanguage.allCases {
            for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                let (model, scan) = try makeModels(language, .result)
                scan.refreshLocalStatus()
                // Die Art mit dem längsten Text, wenn das Apple-Modell auf diesem Mac verfügbar ist.
                scan.recognitionMode = scan.localAvailable && language == .de ? .local : .off
                let view = DesignInspector(selected: 1).environmentObject(model).environmentObject(scan)
                    .environment(\.controlActiveState, .key)
                let size = CGSize(width: ToMeTokens.inspectorWidth.lowerBound, height: 1300)
                try save(await render(view, appearance, size), "inspector-\(language.rawValue)-\(name)")
            }
        }
    }

    // MARK: Seitenleiste und Statusleiste

    func testSidebarFollowsTheStorageFolder() throws {
        let (model, scan) = try makeModels(.de, .empty)
        scan.refreshLaterScans()
        XCTAssertEqual(scan.recentFiles, [])
        let names = try addFiles(to: model.storageFolder)
        scan.refreshLaterScans()
        XCTAssertEqual(scan.recentFiles.map(\.lastPathComponent), names)
        XCTAssertEqual(scan.laterScans.count, 1)
        // Im Finder gelöscht: Der Klick meldet es, und der Eintrag verschwindet.
        let gone = scan.recentFiles[0]
        try FileManager.default.removeItem(at: gone)
        XCTAssertFalse(scan.stillThere(gone))
        XCTAssertEqual(scan.recentFiles.map(\.lastPathComponent), Array(names.dropFirst()))
        XCTAssertTrue(scan.notice?.contains(names[0]) == true)
    }

    /// Allein gezeichnet: Im ganzen Fenster bleibt die Seitenleiste auf den Bildern leer.
    func testRendersSidebar() async throws {
        for language in AppLanguage.allCases {
            for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                let (model, scan) = try makeModels(language, .empty)
                scan.refreshLocalStatus()
                scan.recognitionMode = .off
                try addFiles(to: model.storageFolder)
                scan.refreshLaterScans()
                let view = DesignSidebar {}.environmentObject(model).environmentObject(scan)
                try save(await render(view, appearance, CGSize(width: ToMeTokens.idealSidebarWidth, height: 420)),
                         "sidebar-\(language.rawValue)-\(name)")
            }
        }
    }

    /// Die längsten Texte in der schmalsten Arbeitsfläche: Abzeichen und Zoom müssen ganz bleiben.
    func testRendersNarrowStatusBar() async throws {
        for language in AppLanguage.allCases {
            let (model, scan) = try makeModels(language, .result, tokens: 12_345)
            let badge = ToMeBadge(title: loc("Claude, sendet an Anthropic", "Claude, sends to Anthropic"),
                                  symbol: "icloud.and.arrow.up", help: "", action: {})
            let view = VStack(spacing: 0) {
                Spacer()
                ToMeStatusBar(badge: badge) { DesignStatus() } trailing: { ZoomControl(zoom: PageZoom(defaults: defaults)) }
            }
            .environmentObject(model).environmentObject(scan)
            try save(await render(view, .aqua, CGSize(width: ToMeTokens.minimumCanvasWidth, height: 100)),
                     "status-\(language.rawValue)")
        }
    }

    /// „Später erkennen“ mit fertigem Vorschlag und ohne Auswahl, dazu die bisherige Fassung zum Vergleich.
    func testRendersLaterRecognition() async throws {
        for language in AppLanguage.allCases {
            let (model, scan) = try makeModels(language, .empty)
            try addFiles(to: model.storageFolder)
            scan.refreshLaterScans()
            let item = try XCTUnwrap(scan.laterScans.first)
            let proposal = DocumentProposal(firstPage: 1, lastPage: 1, typeCode: "RE", sender: "Stadtwerke", title: "Jahresabrechnung",
                                            documentDate: Date(timeIntervalSince1970: 1_789_000_000), dateKind: "Rechnungsdatum")
            for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                for (state, view) in [("proposal", LaterRecognitionView(newDesign: true, selected: item, proposal: proposal)),
                                      ("selected", LaterRecognitionView(newDesign: true, selected: item)),
                                      ("start", LaterRecognitionView(newDesign: true)),
                                      ("old", LaterRecognitionView(selected: item, proposal: proposal))] {
                    let shown = view.environmentObject(model).environmentObject(scan).environment(\.controlActiveState, .key)
                    try save(await render(shown, appearance, CGSize(width: 860, height: 592)),
                             "later-\(language.rawValue)-\(name)-\(state)")
                }
            }
        }
    }

    /// Erfundene Dateien, neueste zuerst.
    @discardableResult private func addFiles(to folder: URL) throws -> [String] {
        let names = ["26-09-21_RE_Stadtwerke_Jahresabrechnung_a3f9c2.pdf", "26-09-20_Scan_b71e04.pdf",
                     "26-09-18_BR_Musterverein_Einladung_zur_Mitgliederversammlung_c0d4e8.pdf"]
        for (index, name) in names.enumerated() {
            let url = folder.appendingPathComponent(name)
            try Data().write(to: url)
            try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSince1970: 1_790_000_000 - Double(index) * 1000)],
                                                  ofItemAtPath: url.path)
        }
        return names
    }

    // MARK: Vorschaubilder

    /// Schreibt das Fenster nach build/design-preview: hell und dunkel, Deutsch und Englisch, leer und mit Beispiel-Scan.
    func testRendersPreviews() async throws {
        for language in AppLanguage.allCases {
            for content in Content.allCases {
                let (model, scan) = try makeModels(language, content)
                for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                    let file = "\(language.rawValue)-\(name)-\(content.rawValue)"
                    let picture = try await render(root(model, scan, makeShell()), appearance, ToMeTokens.defaultWindow)
                    XCTAssertEqual(picture.size, ToMeTokens.defaultWindow, file)
                    try save(picture, file)
                }
            }
        }
    }

    /// Die Mindestgröße gilt, und die Spalten füllen das Fenster ohne Überstand. Je nach Mac macht macOS es etwas breiter,
    /// damit alle Spalten passen (auf GitHub Actions 1160 Punkt).
    func testSmallestWindow() async throws {
        for content in Content.allCases {
            let (model, scan) = try makeModels(.de, content)
            let picture = try await render(root(model, scan, makeShell()), .aqua, ToMeTokens.minimumWindow) { window in
                XCTAssertGreaterThanOrEqual(window.contentLayoutRect.size.width, ToMeTokens.minimumWindow.width)
                let split = try XCTUnwrap(Self.splitView(in: window.contentView))
                XCTAssertEqual(split.frame.width, window.contentLayoutRect.size.width)
                // Zu hoher Inhalt schöbe Titel und Statusleiste aus dem Fenster.
                XCTAssertEqual(split.convert(split.bounds, to: nil), window.contentView?.frame, content.rawValue)
            }
            try save(picture, "smallest-\(content.rawValue)")
        }
    }

    // MARK: Feinschliff

    /// Sehr großes Fenster, ohne Seitenleiste und Inspektor, andere Akzentfarbe.
    func testRendersOtherWindows() async throws {
        for content in Content.allCases {
            let (model, scan) = try makeModels(.de, content)
            let large = CGSize(width: 2560, height: 1440)
            let picture = try await render(root(model, scan, makeShell()), .aqua, large)
            XCTAssertEqual(picture.size, large)
            try save(picture, "large-\(content.rawValue)")
            let shell = makeShell()
            shell.showsSidebar = false
            shell.showsInspector = false
            try save(await render(root(model, scan, shell), .darkAqua, ToMeTokens.minimumWindow), "bare-\(content.rawValue)")
        }
        let (model, scan) = try makeModels(.de, .result)
        scan.recognitionMode = .off
        try save(await render(root(model, scan, makeShell()).accentColor(.yellow), .aqua, ToMeTokens.defaultWindow), "accent-yellow")
        let inspector = DesignInspector(selected: 0).environmentObject(model).environmentObject(scan)
            .environment(\.controlActiveState, .key).accentColor(.yellow)
        try save(await render(inspector, .aqua, CGSize(width: 280, height: 1300)), "accent-inspector")
    }

    /// Stapel mit 40 Dokumenten: Aufbau und Wechsel der Auswahl dürfen nicht spürbar hängen.
    func testLargeBatchStaysResponsive() async throws {
        let (model, scan) = try makeModels(.de, .result, documents: 40)
        XCTAssertEqual(scan.step.title, "Alle 40 ablegen")
        let start = Date()
        var editing: TimeInterval = 0
        _ = try await render(root(model, scan, makeShell()), .aqua, ToMeTokens.defaultWindow) { window in
            let edit = Date()
            for number in 0..<10 {
                scan.updateProposal(at: 0) { $0.title = "Titel \(number)" }
                window.contentView?.layoutSubtreeIfNeeded()
                settle(0.01)
            }
            editing = Date().timeIntervalSince(edit)
        }
        // Großzügige Grenzen für langsame Rechner: üblich sind 2,5 und 0,3 s, ohne `LazyVStack` waren es 14 s.
        XCTAssertLessThan(Date().timeIntervalSince(start), 8)
        XCTAssertLessThan(editing, 3)
    }

    /// Sprache und Design wechseln im offenen Fenster; die Toolbar wird dabei neu aufgebaut.
    func testSwitchingWhileTheWindowIsOpen() async throws {
        let (model, scan) = try makeModels(.de, .pages)
        let shell = makeShell()
        _ = try await render(root(model, scan, shell), .aqua, ToMeTokens.defaultWindow) { window in
            for step in 0..<3 {
                for language in AppLanguage.allCases {
                    model.languageChoice = language
                    settle(0.2)
                }
                shell.usesNewDesign = false
                settle(0.2)
                XCTAssertNil(Self.splitView(in: window.contentView), "Runde \(step)")
                shell.usesNewDesign = true
                settle(0.3)
                XCTAssertNotNil(Self.splitView(in: window.contentView), "Runde \(step)")
            }
        }
    }

    /// Schalter aus: die bisherige Oberfläche, zum Vergleich.
    func testRendersOldInterface() async throws {
        for content in Content.allCases {
            let (model, scan) = try makeModels(.de, content), shell = makeShell()
            shell.usesNewDesign = false
            try save(await render(root(model, scan, shell), .aqua, CGSize(width: 760, height: 800)), "old-\(content.rawValue)")
        }
    }

    /// Nur die beiden neuen Abschnitte: Der Reiter „Scanner“ würde im Netzwerk suchen.
    func testRendersSettings() async throws {
        for language in AppLanguage.allCases {
            let (model, _) = try makeModels(language, .empty)
            let view = Form { LanguageSection(); DesignSection(shell: makeShell()) }.formStyle(.grouped).environmentObject(model)
            try save(await render(view, .aqua, CGSize(width: 720, height: 320)), "\(language.rawValue)-settings")
        }
    }

    // MARK: Hilfen

    private func returnKey(isRepeat: Bool = false) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                                       context: nil, characters: "\r", charactersIgnoringModifiers: "\r",
                                       isARepeat: isRepeat, keyCode: 36))
    }

    private enum Content: String, CaseIterable { case empty, pages, result }

    /// Einen Eintrag mit diesem Dienst gibt es nicht.
    private let keychain = KeychainStore(service: "io.github.papertome.tests", account: "none", label: "Test")

    /// Nur der Eintrag der App, nicht die Sprachen des Systems.
    private var ownAppleLanguages: [String]? { defaults.persistentDomain(forName: suite)?["AppleLanguages"] as? [String] }

    /// Jedes Testfenster braucht eine eigene Toolbar-Kennung, siehe `toolbarID`.
    private func makeShell() -> ToMeShellState {
        let shell = ToMeShellState(defaults: UserDefaults(suiteName: suite)!)
        shell.usesNewDesign = true
        shell.showsSidebar = true
        shell.showsInspector = true
        shell.toolbarID = UUID().uuidString
        return shell
    }

    private func root(_ model: AppModel, _ scan: ScanModel, _ shell: ToMeShellState) -> some View {
        RootView(shell: shell, zoom: PageZoom(defaults: defaults)).environment(\.controlActiveState, .key).environmentObject(model).environmentObject(scan)
    }

    /// Beispiel-Scan aus erzeugten Seiten; das Ergebnis enthält erfundene Angaben.
    private func makeModels(_ language: AppLanguage, _ content: Content, tokens: Int? = nil, documents: Int = 2) throws -> (AppModel, ScanModel) {
        let place = folder.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let filing = place.appendingPathComponent("Ablage", isDirectory: true)
        try FileManager.default.createDirectory(at: filing, withIntermediateDirectories: true)
        let settings = AppSettings(defaults: defaults)
        settings.useTestScanner = true
        settings.storageFolder = filing
        let model = AppModel(settings: settings, keychain: keychain)
        model.languageChoice = language
        let store = JobStore(root: place.appendingPathComponent("Auftraege", isDirectory: true))
        if content != .empty {
            let job = try store.create(now: Date(timeIntervalSince1970: 1_790_000_000))
            for number in 1...max(4, documents) {
                try store.addPage(to: job.id, jpeg: TestScanner.makePage(text: "Beispiel \(number)", width: 620, height: 877),
                                  source: .feeder, looksBlank: number == 4 && documents <= 4)
            }
            if content == .result {
                try store.update(job.id) { job in
                    job.state = .ready
                    job.shortID = "a3f9c2"
                    job.inputTokens = tokens
                    job.proposals = [
                        DocumentProposal(firstPage: 1, lastPage: 2, typeCode: "RE", sender: "Stadtwerke", title: "Jahresabrechnung",
                                         documentDate: Date(timeIntervalSince1970: 1_789_000_000), dateKind: "Rechnungsdatum"),
                        DocumentProposal(firstPage: 3, lastPage: 3, typeCode: "BR", sender: "Musterverein", title: "Einladung",
                                         documentDate: nil, dateKind: nil),
                    ]
                    if documents > 2 {
                        job.proposals = (1...documents).map {
                            DocumentProposal(firstPage: $0, lastPage: $0, typeCode: "RE", sender: "Firma \($0)", title: "Rechnung",
                                             documentDate: nil, dateKind: nil)
                        }
                    }
                }
            }
        }
        let scan = ScanModel(app: model, store: store, supportFolder: place)
        scan.resumeOpenJob()
        scan.notice = nil
        XCTAssertEqual(scan.job == nil, content == .empty)
        return (model, scan)
    }

    private static func splitView(in view: NSView?) -> NSSplitView? {
        guard let view else { return nil }
        return view as? NSSplitView ?? view.subviews.lazy.compactMap { splitView(in: $0) }.first
    }

    private func settle(_ seconds: TimeInterval) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }

    private func save(_ picture: NSBitmapImageRep, _ name: String) throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../build.noindex/design-preview", isDirectory: true).standardizedFileURL
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try XCTUnwrap(picture.representation(using: .png, properties: [:]))
            .write(to: folder.appendingPathComponent("\(name).png"))
    }

    /// Zeichnet in ein Fenster, das nie erscheint: `ImageRenderer` kann Seitenleiste, Inspektor und Toolbar nicht abbilden.
    private func render(_ view: some View, _ appearance: NSAppearance.Name, _ size: CGSize,
                        check: (NSWindow) throws -> Void = { _ in }) async throws -> NSBitmapImageRep {
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size),
                              styleMask: [.titled, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        // In Tests gibt es kein Programmpaket, sonst stünde ein Ordner anstelle des App-Symbols.
        let icon = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Support/AppIcon-1024.png")
        NSApp.applicationIconImage = NSImage(contentsOf: icon.standardizedFileURL)
        window.appearance = NSAppearance(named: appearance)
        window.contentViewController = NSHostingController(rootView: view)
        window.setFrame(CGRect(origin: .zero, size: size), display: false)
        defer { window.close() }
        // SwiftUI baut Toolbar und Spalten erst in den nächsten Durchläufen auf, das Vorschaubild kommt danach.
        try await Task.sleep(for: .seconds(0.7))
        let frame = try XCTUnwrap(window.contentView?.superview)
        frame.layoutSubtreeIfNeeded()
        try check(window)
        let picture = try XCTUnwrap(frame.bitmapImageRepForCachingDisplay(in: frame.bounds))
        frame.cacheDisplay(in: frame.bounds, to: picture)
        return picture
    }
}
