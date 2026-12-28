import DocKit
import ScanCore
import SwiftUI

/// Hauptfenster: Quelle und Schalter wählen, scannen, Seiten prüfen.
struct MainView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scan: ScanModel
    @Environment(\.openSettings) private var openSettings
    @State private var confirmDiscard = false
    @State private var showLater = false
    @State private var dropTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            if !model.settings.hasScanner {
                notConfigured
            } else {
                options
                if let notice = scan.notice {
                    NoticeView(text: notice)
                }
                if scan.offerFolderChoice {
                    HStack {
                        Text(loc("Die Seiten bleiben im Scan erhalten. Wählen Sie einen Ordner, in den die App schreiben darf.",
                                 "The pages are kept in the scan. Choose a folder the app is allowed to write to."))
                            .font(.callout)
                        Spacer()
                        Button(loc("Anderen Ordner wählen …", "Choose another folder …")) {
                            model.chooseStorageFolder()
                            scan.offerFolderChoice = !model.folderReady
                        }
                    }
                }
                if let job = scan.job {
                    jobArea(job)
                } else if !scan.filed.isEmpty {
                    filedArea(scan.filed)
                } else {
                    startArea
                }
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .background(Color(nsColor: .windowBackgroundColor))
        // PDF-Dateien und Bilder ins Fenster ziehen.
        // Dateien aus dem Finder kommen als Datei, Fotos aus der Fotos-App als Bild bzw. Dateiversprechen.
        .onDrop(of: [.fileURL, .image, .pdf], isTargeted: $dropTargeted) { providers in
            guard scan.canAddFiles, !providers.isEmpty else { return false }
            scan.addDropped(providers)
            return true
        }
        .overlay {
            if dropTargeted && scan.canAddFiles {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [10, 6]))
                    .overlay(Label(loc("Loslassen zum Hinzufügen", "Drop to add"), systemImage: "plus.circle")
                        .font(.title2.bold()).padding(14)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .controlBackgroundColor))))
                    .padding(8)
                    .allowsHitTesting(false)
            }
        }
        // Beim Umschalten der Sprache alles neu aufbauen.
        .id(model.language)
        .sheet(isPresented: $showLater) {
            LaterRecognitionView()
                .environmentObject(model)
                .environmentObject(scan)
        }
        .sheet(isPresented: $model.showSetupWizard) {
            SetupWizardView()
                .environmentObject(model)
                .interactiveDismissDisabled()
        }
        .discardDialog(isPresented: $confirmDiscard, scan: scan)
    }

    // MARK: - Kopf

    private var header: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 0) {
                Text("Paper to me").font(.title.bold())
                Text(loc("Scannen, benennen, ablegen", "Scan, name, file"))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            if !model.scannerName.isEmpty {
                Label(model.scannerName, systemImage: "printer")
                    .font(.callout)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.primary.opacity(0.06)))
            }
            Button { openSettings() } label: {
                Label(loc("Einstellungen", "Settings"), systemImage: "gearshape")
            }
            .help(loc("Einstellungen", "Settings"))
        }
    }

    private var notConfigured: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(loc("Es ist noch kein Scanner eingerichtet.", "No scanner has been set up yet.")).font(.title3)
            Button(loc("Einrichtung starten", "Start setup")) { model.showSetupWizard = true }
        }
    }

    // MARK: - Optionen

    private var options: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "tray.and.arrow.down").font(.title3).foregroundStyle(Color.accentColor).frame(width: 28)
                Text(loc("Quelle", "Source")).font(.body.weight(.medium))
                Spacer()
                SourcePicker().frame(width: 260)
            }
            Divider()
            RecognitionOptions()
        }
        .card()
    }

    // MARK: - Ohne Auftrag

    @ViewBuilder
    private var startArea: some View {
        VStack(spacing: 16) {
            if scan.isScanning {
                progress
            } else {
                Image(systemName: scan.effectiveSource == .feeder ? "doc.on.doc" : "doc.viewfinder")
                    .font(.system(size: 52, weight: .light))
                    .foregroundStyle(Color.accentColor)
                Text(scan.effectiveSource == .feeder
                     ? loc("Legen Sie die Blätter in den Einzug oben am Drucker.", "Put the sheets in the feeder on top of the printer.")
                     : loc("Legen Sie die erste Seite mit der Schrift nach unten auf das Glas.", "Place the first page face down on the glass."))
                    .font(.title3)
                    .multilineTextAlignment(.center)
                Button { scan.scan() } label: {
                    Label(loc("Scannen", "Scan"), systemImage: "scanner")
                        .font(.title2.bold())
                        .frame(width: 240, height: 44)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                HStack(spacing: 6) {
                    Text(loc("oder", "or")).foregroundStyle(.secondary)
                    Button {
                        scan.chooseFiles()
                    } label: {
                        Label(loc("PDF oder Bild hinzufügen …", "Add PDF or image …"), systemImage: "doc.badge.plus")
                    }
                    Text(loc("(auch per Ziehen ins Fenster)", "(or drag into the window)"))
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .card()
        if !scan.isScanning && !scan.laterScans.isEmpty && scan.recognitionAvailable {
            laterCard
        }
    }

    /// Hinweis auf Scans, die ohne Inhaltserkennung abgelegt wurden.
    private var laterCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "clock.arrow.circlepath").font(.title3).foregroundStyle(Color.accentColor).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(scan.laterScans.count == 1
                     ? loc("1 Scan wurde ohne Inhaltserkennung abgelegt.", "1 scan was saved without content recognition.")
                     : loc("\(scan.laterScans.count) Scans wurden ohne Inhaltserkennung abgelegt.",
                           "\(scan.laterScans.count) scans were saved without content recognition."))
                    .font(.body.weight(.medium))
                Text(loc("Claude kann sie nachträglich benennen.", "Claude can name them afterwards."))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Button(loc("Später erkennen …", "Recognise later …")) { showLater = true }
        }
        .card(padding: 14)
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: 6) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let seconds = max(0, Int(context.date.timeIntervalSince(scan.runStarted)))
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        ProgressView().controlSize(.small)
                        Text(progressText)
                        Text("\(seconds) s").monospacedDigit().foregroundStyle(.secondary)
                        Spacer()
                        Button(loc("Abbrechen", "Cancel")) { scan.cancelScan() }
                    }
                    if seconds >= 90 {
                        Text(ScanHints.slow)
                            .font(.caption)
                    }
                }
            }
            if case .scanning(.feeder) = scan.phase {
                Text(ScanHints.feederCancel)
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .card(padding: 14)
    }

    private var progressText: String {
        let next = (scan.job?.pages.count ?? 0) + 1
        if case .scanning(.feeder) = scan.phase {
            return loc("Einzug läuft – Seite \(next) wird eingezogen …", "Feeder running – feeding page \(next) …")
        }
        return loc("Seite \(next) wird gescannt. Das dauert etwa eine halbe Minute …",
                   "Scanning page \(next). This takes about half a minute …")
    }

    // MARK: - Mit Auftrag

    @ViewBuilder
    private func jobArea(_ job: ScanJob) -> some View {
        switch job.state {
        case .scanning: pagesArea(job)
        case .scanned: processingArea(job)
        case .ready: resultArea(job)
        }
    }

    @ViewBuilder
    private func pagesArea(_ job: ScanJob) -> some View {
        let included = job.includedPages.count
        let excluded = job.pages.count - included
        VStack(alignment: .leading, spacing: 12) {
            Text(loc("\(ScanModel.pages(included)) übernommen", "\(ScanModel.pages(included)) kept")
                 + (excluded > 0 ? loc(", \(excluded) aussortiert", ", \(excluded) set aside") : ""))
                .font(.headline)
            PageGrid(job: job)
            if let fronts = scan.frontsAwaitingBacks {
                backsCard(fronts)
            } else if job.duplex != nil && !scan.isScanning {
                HStack(spacing: 10) {
                    Image(systemName: "doc.on.doc").foregroundStyle(Color.accentColor)
                    Text(ScanHints.sortedSheets)
                        .font(.callout)
                    Spacer()
                    Button(loc("Rückseiten andersherum", "Reverse back sides")) { scan.flipDuplexBacks() }
                }
                .card(padding: 12)
            }
            if scan.isScanning {
                progress
            } else {
                HStack {
                    Button(loc("Verwerfen …", "Discard …"), role: .destructive) { confirmDiscard = true }
                    Spacer()
                    Button {
                        scan.chooseFiles()
                    } label: {
                        Label(loc("Datei hinzufügen …", "Add file …"), systemImage: "doc.badge.plus")
                    }
                    Button(scan.effectiveSource == .feeder ? loc("Weiter scannen (Einzug)", "Continue scanning (feeder)")
                                                           : loc("Weitere Seite (Flachbett)", "Another page (flatbed)")) {
                        scan.scan()
                    }
                    Button { scan.finish() } label: {
                        Label(loc("Fertig", "Done"), systemImage: "checkmark")
                            .font(.title3.bold())
                            .frame(minWidth: 140, minHeight: 32)
                    }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
    }

    /// Nach einem Einzug-Durchgang: Rückseiten der Blätter scannen (manuell beidseitig).
    private func backsCard(_ fronts: FeederPass) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "arrow.triangle.2.circlepath.doc.on.clipboard")
                .font(.title2).foregroundStyle(Color.accentColor).frame(width: 32)
            VStack(alignment: .leading, spacing: 3) {
                Text(loc("Rückseiten auch scannen?", "Scan the back sides too?")).font(.body.weight(.medium))
                Text(ScanHints.turnStack(fronts.count))
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            Button {
                scan.scanBacks()
            } label: {
                Label(loc("Rückseiten scannen", "Scan back sides"), systemImage: "scanner")
            }
            .controlSize(.large)
        }
        .card(padding: 14)
    }

    /// Texterkennung und PDF-Bau laufen, oder sind fehlgeschlagen (dann mit Wiederholen).
    @ViewBuilder
    private func processingArea(_ job: ScanJob) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(ScanModel.pages(job.includedPages.count)).font(.headline)
            PageGrid(job: job)
            if case .processing(let text) = scan.phase {
                HStack(spacing: 12) {
                    ProgressView().controlSize(.small)
                    Text(text)
                }
            } else {
                HStack {
                    Button(loc("Verwerfen …", "Discard …"), role: .destructive) { confirmDiscard = true }
                    Button(loc("Zurück zu den Seiten", "Back to pages")) { scan.backToPages() }
                    Spacer()
                    Button(loc("Jetzt verarbeiten", "Process now")) { scan.process() }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(.top, 20)
    }

    /// Ergebnisliste: erscheint immer vor dem Ablegen (Entscheidung 15.11.2026). Bei Stapeln ein Eintrag
    /// je Dokument, mit Trennen und Zusammenlegen.
    @ViewBuilder
    private func resultArea(_ job: ScanJob) -> some View {
        let documents = scan.proposals
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(documents.count > 1 ? loc("Ergebnis: \(documents.count) Dokumente", "Result: \(documents.count) documents")
                                         : loc("Ergebnis", "Result")).font(.title2.bold())
                Spacer()
                if let cost = job.recognitionCost {
                    Text(cost + " ·").font(.caption).foregroundStyle(.secondary)
                }
                Text(loc("Ablage: ", "Saving to: ") + model.storageFolder.path(percentEncoded: false))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if documents.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            RecognitionMissing(job: job)
                            Divider()
                            LabeledContent(loc("Dateiname", "File name")) {
                                FileNameText(name: scan.proposedName(at: nil))
                            }
                            LabeledContent(loc("Seiten", "Pages")) { Text("\(job.includedPages.count)") }
                        }
                        .card()
                    } else {
                        ForEach(Array(documents.enumerated()), id: \.element.firstPage) { index, document in
                            DocumentCard(index: index, documents: documents, scanDate: job.createdAt)
                        }
                    }
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 4)
            }
            if case .processing(let text) = scan.phase {
                HStack(spacing: 12) { ProgressView().controlSize(.small); Text(text) }
            } else {
                HStack {
                    Button(loc("Verwerfen …", "Discard …"), role: .destructive) { confirmDiscard = true }
                        .disabled(scan.anyFiled)
                    Button(loc("Zurück zu den Seiten", "Back to pages")) { scan.backToPages() }
                        .disabled(scan.anyFiled)
                    Spacer()
                    Button(documents.count > 1 ? loc("Alle \(documents.count) ablegen", "Save all \(documents.count)")
                                               : loc("Ablegen", "Save")) { scan.fileDocuments() }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
    }

    private func filedArea(_ urls: [URL]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(.green)
                Text(urls.count == 1 ? loc("Abgelegt", "Saved") : loc("\(urls.count) Dokumente abgelegt", "\(urls.count) documents saved"))
                    .font(.title2.bold())
            }
            VStack(alignment: .leading, spacing: 6) {
                ForEach(urls, id: \.self) { url in
                    Label { FileNameText(name: url.lastPathComponent) } icon: {
                        Image(systemName: "doc.richtext").foregroundStyle(.secondary)
                    }
                }
            }
            if let folder = urls.first?.deletingLastPathComponent() {
                Text(loc("im Ordner", "in the folder") + " \(folder.path(percentEncoded: false))").foregroundStyle(.secondary)
            }
            HStack {
                Button(loc("Im Finder zeigen", "Show in Finder")) { scan.revealFiled() }
                Spacer()
                Button(loc("Neuer Scan", "New scan")) { scan.startNew() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .card(padding: 20)
    }
}
