import DocKit
import ScanCore
import SwiftUI

/// Arbeitsfläche: je nach Stand Anleitung, Seiten, Ergebnis oder „Abgelegt“ auf grauer Fläche.
struct DesignCanvas: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scan: ScanModel
    let zoom: PageZoom
    let recognizeLater: () -> Void
    @State private var dropTargeted = false

    var body: some View {
        GeometryReader { area in
            ScrollView {
                content
                    .environment(\.previewScale, zoom.scale)
                    .padding(24)
                    .frame(maxWidth: .infinity, minHeight: area.size.height, alignment: .top)
            }
        }
        // Hinweis und Leiste schweben; darunter lässt sich der Inhalt ganz hervorscrollen.
        .safeAreaInset(edge: .top, spacing: 0) { NoticeBar() }
        .safeAreaInset(edge: .bottom, spacing: 0) { ScanBar() }
        .background(Color(nsColor: .underPageBackgroundColor))
        .animation(ToMeTokens.fade, value: scan.notice)
        .animation(ToMeTokens.fade, value: scan.step)
        .overlay {
            if dropTargeted && scan.canAddFiles { Rectangle().strokeBorder(Color.accentColor, lineWidth: 4).allowsHitTesting(false) }
        }
        .onDrop(of: [.fileURL, .image, .pdf], isTargeted: $dropTargeted) { providers in
            guard model.settings.hasScanner, scan.canAddFiles, !providers.isEmpty else { return false }
            scan.addDropped(providers)
            return true
        }
        .onAppear { scan.refreshLocalStatus() }
    }

    @ViewBuilder private var content: some View {
        if !model.settings.hasScanner {
            message(symbol: "scanner", loc("Es ist noch kein Scanner eingerichtet.", "No scanner has been set up yet.")) {
                Button(loc("Einrichtung starten", "Start Setup")) { model.showSetupWizard = true }.controlSize(.large)
            }
        } else if let job = scan.job {
            VStack(spacing: 24) {
                // Vorläufig hier, bis der Inspektor sie übernimmt.
                RecognitionOptions().card()
                if job.state == .ready { result(job) } else { pages(job) }
            }
        } else if !scan.filed.isEmpty {
            filed(scan.filed)
        } else {
            VStack(spacing: 24) {
                RecognitionOptions().card()
                start
            }
        }
    }

    // MARK: Ohne Scan

    @ViewBuilder private var start: some View {
        let feeder = scan.effectiveSource == .feeder
        message(symbol: feeder ? "doc.on.doc" : "doc.viewfinder",
                feeder ? loc("Legen Sie die Blätter in den Einzug oben am Drucker.", "Put the sheets in the feeder on top of the printer.")
                       : loc("Legen Sie die erste Seite mit der Schrift nach unten auf das Glas.", "Place the first page face down on the glass.")) {
            HStack(spacing: ToMeTokens.spacing) {
                Button(loc("Scannen", "Scan")) { scan.scan() }
                Button(loc("PDF oder Bild hinzufügen …", "Add PDF or Image…")) { scan.chooseFiles() }
            }
            .controlSize(.large)
            .disabled(scan.isScanning)
            // Vorläufig hier, bis die Seitenleiste den Eintrag hat.
            if !scan.laterScans.isEmpty && scan.recognitionAvailable {
                Button(loc("Später erkennen (\(scan.laterScans.count)) …", "Recognise Later (\(scan.laterScans.count))…"),
                       action: recognizeLater)
                    .disabled(scan.isScanning)
            }
        }
    }

    private func message(symbol: String, _ text: String, @ViewBuilder actions: () -> some View) -> some View {
        VStack(spacing: 16) {
            Image(systemName: symbol)
                .font(.system(size: 52, weight: .light))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(text).font(.title3).foregroundStyle(.secondary).multilineTextAlignment(.center)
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
        return VStack(alignment: .leading, spacing: 16) {
            if documents.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    RecognitionMissing(job: job)
                    Divider()
                    LabeledContent(loc("Dateiname", "File name")) { FileNameText(name: scan.proposedName(at: nil)) }
                }
                .card()
                pages(job)
            } else {
                ForEach(Array(documents.enumerated()), id: \.element.firstPage) { index, _ in
                    DocumentCard(index: index, documents: documents, scanDate: job.createdAt)
                }
            }
        }
    }

    // MARK: Abgelegt

    private func filed(_ urls: [URL]) -> some View {
        message(symbol: "checkmark.circle", urls.count == 1 ? loc("Abgelegt", "Saved")
                                                             : loc("\(urls.count) Dokumente abgelegt", "\(urls.count) documents saved")) {
            VStack(spacing: 6) { ForEach(urls, id: \.self) { FileNameText(name: $0.lastPathComponent) } }
            if let folder = urls.first?.deletingLastPathComponent() {
                Text(loc("im Ordner", "in the folder") + " \(folder.path(percentEncoded: false))")
                    .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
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
            ToMeFloatingBar {
                HStack(alignment: .top, spacing: ToMeTokens.spacing) {
                    Image(systemName: "info.circle").foregroundStyle(.secondary).accessibilityLabel(loc("Hinweis", "Note"))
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
            .frame(maxWidth: 640)
            .padding(.top, ToMeTokens.spacing * 1.5)
            .padding(.horizontal, 24)
        }
    }
}

/// Schwebende Leiste: Quelle und nächste Seite, darunter die Rückseiten. Während des Scannens die Hinweise dazu.
struct ScanBar: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scan: ScanModel

    var body: some View {
        if isVisible {
            ToMeFloatingBar {
                if case .scanning(let source) = scan.phase { waiting(source) } else { choices }
            }
            .frame(maxWidth: 640)
            .padding(.horizontal, 24)
        }
    }

    private var isVisible: Bool {
        guard model.settings.hasScanner else { return false }
        if case .processing = scan.phase { return false }
        return scan.step == .scan || scan.step == .finish
    }

    private var choices: some View {
        VStack(spacing: ToMeTokens.spacing) {
            HStack(spacing: ToMeTokens.spacing) {
                SourcePicker().fixedSize()
                if scan.job != nil {
                    Button(scan.effectiveSource == .feeder ? loc("Weiter scannen", "Continue Scanning")
                                                           : loc("Weitere Seite", "Another Page")) { scan.scan() }
                }
            }
            if let fronts = scan.frontsAwaitingBacks {
                Divider()
                row(title: loc("Rückseiten auch scannen?", "Scan the back sides too?"), ScanHints.turnStack(fronts.count),
                    loc("Rückseiten scannen", "Scan Back Sides")) { scan.scanBacks() }
            } else if scan.job?.duplex != nil {
                Divider()
                row(title: nil, ScanHints.sortedSheets, loc("Rückseiten andersherum", "Reverse Back Sides")) { scan.flipDuplexBacks() }
            }
        }
    }

    private func row(title: String?, _ text: String, _ button: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: ToMeTokens.spacing * 1.5) {
            VStack(alignment: .leading, spacing: 2) {
                if let title { Text(title).fontWeight(.medium) }
                Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button(button, action: action).fixedSize()
        }
    }

    private func waiting(_ source: ScanSource) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(alignment: .leading, spacing: 4) {
                if source == .feeder {
                    Text(ScanHints.feederCancel)
                } else {
                    Text(loc("Eine Seite dauert etwa eine halbe Minute.", "A page takes about half a minute."))
                }
                if scan.seconds(at: context.date) >= 90 { Text(ScanHints.slow) }
            }
            .font(.callout)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Linke Seite der Statusleiste: Scanner, beim Arbeiten der Fortschritt.
struct DesignStatus: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scan: ScanModel

    var body: some View {
        switch scan.phase {
        case .idle:
            if !model.scannerName.isEmpty { Label(model.scannerName, systemImage: "scanner") }
            if scan.job?.state == .ready, let cost = scan.job?.recognitionCost { Text(cost) }
        case .processing(let text):
            ProgressView().controlSize(.small)
            Text(text)
        case .scanning:
            ProgressView().controlSize(.small)
            Text(loc("Seite \((scan.job?.pages.count ?? 0) + 1) wird gescannt …", "Scanning page \((scan.job?.pages.count ?? 0) + 1) …"))
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text("\(scan.seconds(at: context.date)) s").monospacedDigit()
            }
            Button(loc("Abbrechen", "Cancel")) { scan.cancelScan() }.controlSize(.small)
        }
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
