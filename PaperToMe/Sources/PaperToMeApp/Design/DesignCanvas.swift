import DocKit
import ScanCore
import SwiftUI
import ToMeKit

/// Arbeitsfläche: je nach Stand Anleitung, Seiten, Ergebnis oder „Abgelegt“ auf grauer Fläche.
struct DesignCanvas: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scan: ScanModel
    let zoom: PageZoom
    /// Das gewählte Dokument des Ergebnisses.
    let selected: Int?
    let select: (DocumentProposal) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dropTargeted = false

    var body: some View {
        GeometryReader { area in
            ScrollView {
                content
                    .environment(\.previewScale, zoom.scale)
                    .environment(\.readablePageLabels, true)
                    .padding(24)
                    .frame(maxWidth: .infinity, minHeight: area.size.height,
                           alignment: scan.job == nil || !model.settings.hasScanner ? .center : .top)
            }
        }
        // Hinweis und Leiste schweben; darunter lässt sich der Inhalt ganz hervorscrollen.
        .safeAreaInset(edge: .top, spacing: 0) { NoticeBar() }
        .safeAreaInset(edge: .bottom, spacing: 0) { ActionBar() }
        .background(Color(nsColor: .underPageBackgroundColor))
        .animation(reduceMotion ? nil : ToMeTokens.fade, value: scan.notice)
        .animation(reduceMotion ? nil : ToMeTokens.fade, value: scan.step)
        .overlay {
            if dropTargeted && scan.canAddFiles { Rectangle().strokeBorder(Color.accentColor, lineWidth: 4).allowsHitTesting(false) }
        }
        .onDrop(of: [.fileURL, .image, .pdf], isTargeted: $dropTargeted) { providers in
            guard model.settings.hasScanner, scan.canAddFiles, !providers.isEmpty else { return false }
            scan.addDropped(providers)
            return true
        }
        .onAppear { scan.refreshLocalStatus() }
        // Der Hinweis erscheint abseits des Fokus; VoiceOver sagt ihn deshalb an.
        .onChange(of: scan.notice) { if let notice = scan.notice { AccessibilityNotification.Announcement(notice).post() } }
    }

    @ViewBuilder private var content: some View {
        if !model.settings.hasScanner {
            welcome(loc("Es ist noch kein Scanner eingerichtet.", "No scanner has been set up yet.")) {
                Button(loc("Einrichtung starten", "Start Setup")) { model.showSetupWizard = true }.controlSize(.large)
            }
        } else if let job = scan.job {
            if job.state == .ready { result(job) } else { pages(job) }
        } else if !scan.filed.isEmpty {
            filed(scan.filed)
        } else {
            start
        }
    }

    // MARK: Ohne Scan

    @ViewBuilder private var start: some View {
        let feeder = scan.effectiveSource == .feeder
        welcome(feeder ? loc("Legen Sie die Blätter in den Einzug oben am Drucker.", "Put the sheets in the feeder on top of the printer.")
                       : loc("Legen Sie die erste Seite mit der Schrift nach unten auf das Glas.", "Place the first page face down on the glass.")) {
            Button(loc("PDF oder Bild hinzufügen …", "Add PDF or Image…")) { scan.chooseFiles() }
                .controlSize(.large)
                .disabled(scan.isScanning)
        }
    }

    private func welcome(_ text: String, @ViewBuilder actions: () -> some View) -> some View {
        ToMeEmptyState(icon: NSApp.applicationIconImage, name: "Paper to me",
                       claim: AppIdentity.claim, text: text, actions: actions)
    }

    private func message(symbol: String, _ text: String, @ViewBuilder actions: () -> some View) -> some View {
        VStack(spacing: 16) {
            Image(systemName: symbol)
                .font(.system(size: 52, weight: .light))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(text).font(.title2.weight(.semibold)).multilineTextAlignment(.center)
            actions()
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
    }

    // MARK: Seiten

    private func pages(_ job: ScanJob) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120 * zoom.scale), spacing: 20)], spacing: 20) {
            ForEach(Array(job.pages.enumerated()), id: \.element.file) { index, page in
                PageCell(job: job, index: index, page: page)
                    .contextMenu {
                        Button(page.excluded ? loc("Doch übernehmen", "Keep After All") : loc("Weglassen", "Leave Out")) {
                            scan.toggleExcluded(pageIndex: index)
                        }
                        .disabled(scan.isScanning || job.state != .scanning)
                    }
            }
        }
    }

    // MARK: Ergebnis

    private func result(_ job: ScanJob) -> some View {
        let documents = scan.proposals
        // Lazy: Sonst zeichnet ein Stapel mit vielen Dokumenten auch alle unsichtbaren Karten.
        return LazyVStack(alignment: .leading, spacing: 16) {
            if documents.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    RecognitionMissing(job: job)
                    Divider()
                    LabeledContent(loc("Dateiname", "File name")) { FileNameText(name: scan.proposedName(at: nil)) }
                }
                .card()
                pages(job)
            } else {
                ForEach(Array(documents.enumerated()), id: \.element.firstPage) { index, document in
                    DocumentCard(index: index, documents: documents, scanDate: job.createdAt, showsFields: false)
                        .overlay {
                            if index == selected { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.accentColor, lineWidth: 2) }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { select(document) }
                        .accessibilityElement(children: .contain)
                        .accessibilityAddTraits(index == selected ? .isSelected : [])
                        .accessibilityAction(named: loc("Angaben bearbeiten", "Edit details")) { select(document) }
                }
            }
        }
        // In sehr großen Fenstern stünden Text und Knöpfe einer Karte sonst weit auseinander.
        .frame(maxWidth: documents.isEmpty ? .infinity : 1000)
    }

    // MARK: Abgelegt

    private func filed(_ urls: [URL]) -> some View {
        message(symbol: "checkmark.circle", urls.count == 1 ? loc("Abgelegt", "Saved")
                                                             : loc("\(urls.count) Dokumente abgelegt", "\(urls.count) documents saved")) {
            VStack(spacing: 6) { ForEach(urls, id: \.self) { FileNameText(name: $0.lastPathComponent) } }
            if let folder = urls.first?.deletingLastPathComponent() {
                Text(loc("im Ordner", "in the folder") + " \(folder.path(percentEncoded: false))")
                    .multilineTextAlignment(.center)
            }
            Button(loc("Im Finder zeigen", "Show in Finder")) { scan.revealFiled() }.controlSize(.large)
        }
    }
}

/// Schwebender Hinweis am oberen Rand, schließbar. Nach einem Problem mit dem Ordner auch der Knopf für einen anderen.
struct NoticeBar: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scan: ScanModel

    var body: some View {
        if model.settings.hasScanner, scan.notice != nil || scan.offerFolderChoice {
            FloatingPanel {
                HStack(alignment: .top, spacing: ToMeTokens.spacing) {
                    Image(systemName: "info.circle").accessibilityLabel(loc("Hinweis", "Note"))
                    VStack(alignment: .leading, spacing: ToMeTokens.spacing) {
                        if let notice = scan.notice { Text(notice).fixedSize(horizontal: false, vertical: true) }
                        if scan.offerFolderChoice {
                            Text(loc("Die Seiten bleiben im Scan erhalten. Wählen Sie einen Ordner, in den die App schreiben darf.",
                                     "The pages are kept in the scan. Choose a folder the app is allowed to write to."))
                                .fixedSize(horizontal: false, vertical: true)
                            Button(loc("Anderen Ordner wählen …", "Choose Another Folder…")) {
                                model.chooseStorageFolder()
                                scan.offerFolderChoice = !model.folderReady
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    Button {
                        scan.notice = nil
                        scan.offerFolderChoice = false
                    } label: {
                        Label(loc("Hinweis schließen", "Close note"), systemImage: "xmark").labelStyle(.iconOnly)
                    }
                    .buttonStyle(.borderless)
                    .help(loc("Hinweis schließen", "Close note"))
                }
            }
            .frame(maxWidth: 760)
            .padding(.top, 16)
            .padding(.horizontal, 24)
        }
    }
}

/// Leiste unten auf der Arbeitsfläche: links Quelle und nächste Seite, rechts groß die Hauptaktion. Sie steht in jedem
/// Schritt an derselben Stelle. Während der Arbeit zeigt sie den Fortschritt.
struct ActionBar: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scan: ScanModel

    var body: some View {
        if model.settings.hasScanner {
            VStack(spacing: ToMeTokens.spacing * 1.5) {
                backs
                FloatingPanel {
                    switch scan.phase {
                    case .idle:
                        // Bei sehr schmaler Arbeitsfläche untereinander.
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 12) { choices; Spacer(minLength: 12); mainAction }
                            VStack(spacing: 12) { HStack(spacing: 12) { choices }; mainAction }
                        }
                    case .processing(let text):
                        HStack(spacing: 12) { ProgressView().controlSize(.small); Text(text).font(.title3); Spacer(minLength: 0) }
                            .frame(minHeight: 40)
                    case .scanning(let source):
                        scanning(source)
                    }
                }
            }
            .frame(maxWidth: 760)
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
    }

    private var mainAction: some View {
        let step = scan.step
        return Button {
            let editing = NSApp.keyWindow?.firstResponder is NSText
            if ScanStep.accepts(NSApp.currentEvent, editing: editing) { scan.perform(step) }
        } label: {
            Label(step.title, systemImage: step.symbol)
                .font(.title2.weight(.semibold))
                .padding(.horizontal, 12)
                .frame(minWidth: 180, minHeight: 40)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .fixedSize()
        .keyboardShortcut(.return, modifiers: [])
        .help(step.help)
    }

    @ViewBuilder private var choices: some View {
        switch scan.step {
        case .scan, .finish:
            SourcePicker().fixedSize().controlSize(.large)
            if scan.job != nil {
                Button(scan.effectiveSource == .feeder ? loc("Weiter scannen", "Continue Scanning")
                                                       : loc("Weitere Seite", "Another Page")) { scan.scan() }
                    .controlSize(.large)
                    .fixedSize()
            }
        case .file:
            Label(loc("Ablage in „\(model.storageFolder.lastPathComponent)“", "Saves in “\(model.storageFolder.lastPathComponent)”"),
                  systemImage: "folder")
                .lineLimit(1)
                .truncationMode(.middle)
                .help(model.storageFolder.path(percentEncoded: false))
        case .process, .startNew:
            EmptyView()
        }
    }

    private func scanning(_ source: ScanSource) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let seconds = scan.seconds(at: context.date), page = (scan.job?.pages.count ?? 0) + 1
            HStack(spacing: 12) {
                ProgressView().controlSize(.small)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: ToMeTokens.spacing) {
                        Text(loc("Seite \(page) wird gescannt …", "Scanning page \(page) …")).font(.title3.weight(.semibold))
                        Text("\(seconds) s").font(.title3).monospacedDigit()
                    }
                    Text(source == .feeder ? ScanHints.feederCancel
                                           : loc("Eine Seite dauert etwa eine halbe Minute.", "A page takes about half a minute."))
                    if seconds >= 90 { Text(ScanHints.slow) }
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 12)
                Button(loc("Abbrechen", "Cancel")) { scan.cancelScan() }.controlSize(.large).fixedSize()
            }
            .frame(minHeight: 40)
        }
    }

    // MARK: Rückseiten

    @ViewBuilder private var backs: some View {
        if let fronts = scan.frontsAwaitingBacks {
            FloatingPanel {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(loc("Rückseiten auch scannen?", "Scan the back sides too?")).font(.title3.weight(.semibold))
                        ForEach(Array(ScanHints.turnSteps(fronts.count).enumerated()), id: \.offset) { number, step in
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(verbatim: "\(number + 1).").monospacedDigit().fontWeight(.semibold)
                                Text(step).fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    Spacer(minLength: 0)
                    Button(loc("Rückseiten scannen", "Scan Back Sides")) { scan.scanBacks() }.controlSize(.large).fixedSize()
                }
            }
        } else if scan.job?.duplex != nil, scan.step == .finish, !scan.isScanning {
            FloatingPanel {
                HStack(spacing: 16) {
                    Text(ScanHints.sortedSheets).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button(loc("Rückseiten andersherum", "Reverse Back Sides")) { scan.flipDuplexBacks() }
                        .controlSize(.large)
                        .fixedSize()
                }
            }
        }
    }
}

/// Schwebende Fläche mit deckendem Grund: Auf durchscheinendem Material waren längere Texte schlecht zu lesen.
struct FloatingPanel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .font(.body)
            .foregroundStyle(.primary)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.separator) }
            .shadow(color: .black.opacity(0.2), radius: 10, y: 3)
    }
}

/// Linke Seite der Statusleiste: Scanner, Seitenzahl und Kosten der Erkennung. Wird es eng, entfällt zuerst der Scanner.
struct DesignStatus: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scan: ScanModel

    var body: some View {
        if scan.job == nil {
            scanner
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { scanner; details }
                HStack(spacing: 12) { details }
                pages
            }
        }
    }

    @ViewBuilder private var scanner: some View {
        if !model.scannerName.isEmpty { Label(model.scannerName, systemImage: "scanner") }
    }

    /// Seiten, die im PDF landen; der Untertitel oben nennt im Ergebnis die Dokumente.
    @ViewBuilder private var pages: some View {
        if let job = scan.job { Text(ScanModel.pages(job.includedPages.count)) }
    }

    @ViewBuilder private var details: some View {
        pages
        if scan.job?.state == .ready, let cost = scan.job?.recognitionCost { Text(cost) }
    }
}

/// Zoom der Seitenvorschauen, nur wenn welche zu sehen sind.
struct ZoomControl: View {
    let zoom: PageZoom

    var body: some View {
        HStack(spacing: 4) {
            button(loc("Verkleinern", "Zoom Out"), "minus.magnifyingglass", "⌘−") { zoom.zoomOut() }.disabled(!zoom.canZoomOut)
            Text(verbatim: "\(Int(zoom.scale * 100)) %").monospacedDigit().frame(minWidth: 40)
            button(loc("Vergrößern", "Zoom In"), "plus.magnifyingglass", "⌘+") { zoom.zoomIn() }.disabled(!zoom.canZoomIn)
        }
    }

    private func button(_ title: String, _ symbol: String, _ keys: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: symbol).labelStyle(.iconOnly) }
            .buttonStyle(.borderless)
            .help(loc("Vorschauen", "Previews") + ": \(title) (\(keys))")
    }
}
