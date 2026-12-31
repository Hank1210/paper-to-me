import DocKit
import ScanCore
import SwiftUI

// Ansichten, die bisherige Oberfläche und neues Design gemeinsam nutzen.

extension View {
    /// Rückfrage vor dem Verwerfen, für beide Oberflächen gleich.
    func discardDialog(isPresented: Binding<Bool>, scan: ScanModel) -> some View {
        confirmationDialog(loc("Diesen Scan verwerfen?", "Discard this scan?"), isPresented: isPresented) {
            Button(loc("Verwerfen", "Discard"), role: .destructive) { scan.discard() }
            Button(loc("Abbrechen", "Cancel"), role: .cancel) {}
        } message: {
            Text(loc("Alle \(ScanModel.pages(scan.job?.pages.count ?? 0)) dieses Scans werden gelöscht.",
                     "All \(ScanModel.pages(scan.job?.pages.count ?? 0)) of this scan will be deleted."))
        }
    }
}

/// Flachbett oder Einzug.
struct SourcePicker: View {
    @EnvironmentObject private var scan: ScanModel

    var body: some View {
        Picker(loc("Quelle", "Source"), selection: $scan.source) {
            Label(loc("Flachbett", "Flatbed"), systemImage: "rectangle.portrait").tag(ScanSource.platen)
            if scan.feederAvailable {
                Label(loc("Einzug", "Feeder"), systemImage: "doc.on.doc").tag(ScanSource.feeder)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .disabled(scan.isScanning)
    }
}

/// Womit der Inhalt erkannt wird, Stapel trennen und was dabei den Mac verlässt.
struct RecognitionOptions: View {
    @EnvironmentObject private var scan: ScanModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            recognitionRow
            Divider()
            OptionRow(systemImage: "rectangle.split.3x1",
                      title: loc("Stapel in einzelne Dokumente trennen", "Split batch into separate documents"),
                      detail: ScanHints.split(scan.effectiveMode),
                      isOn: $scan.splitBatch,
                      enabled: scan.effectiveMode == .claude)
            if scan.effectiveSplit {
                HStack(spacing: 8) {
                    Text(loc("Bei schwierigen Stapeln hilft ein Trennblatt zwischen den Dokumenten.",
                             "For difficult batches, a separator sheet between the documents helps."))
                        .font(.callout).foregroundStyle(.secondary)
                    Button(loc("Trennblatt drucken …", "Print separator sheet …")) { scan.openSeparatorSheet() }
                        .controlSize(.small)
                }
                .padding(.leading, 40)
            }
            dataSharingHint
        }
    }

    /// Auswahl, womit der Inhalt erkannt wird: Aus, Lokal (Apple), Claude. Nicht verfügbare Arten sind
    /// ausgegraut, mit Grund darunter.
    private var recognitionRow: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "text.viewfinder")
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 6) {
                Text(loc("Inhalt erkennen und benennen", "Recognise and name content")).font(.body.weight(.medium))
                HStack(spacing: 0) {
                    ForEach(RecognitionMode.allCases, id: \.self) { mode in
                        modeButton(mode)
                    }
                }
                .fixedSize()
                .disabled(scan.isScanning)
                Text(recognitionDetail).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .onAppear { scan.refreshLocalStatus() }
    }

    private func modeButton(_ mode: RecognitionMode) -> some View {
        let selected = scan.recognitionMode == mode
        let available = scan.isAvailable(mode)
        return Button {
            scan.recognitionMode = mode
        } label: {
            Label(mode.label, systemImage: mode == .off ? "nosign" : mode == .local ? "lock.laptopcomputer" : "icloud")
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .frame(minWidth: 110)
                .background(Rectangle().fill(selected ? Color.accentColor : Color.primary.opacity(0.06)))
                .foregroundStyle(selected ? Color.white : (available ? Color.primary : Color.secondary))
        }
        .buttonStyle(.plain)
        .disabled(!available)
        .overlay(Rectangle().stroke(Color.primary.opacity(0.12), lineWidth: 0.5))
        .help(available ? "" : (mode == .local ? scan.localStatus.explanation
                                               : loc("Dafür fehlt der API-Schlüssel (Einstellungen → Allgemein).",
                                                     "This needs the API key (Settings → General).")))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var recognitionDetail: String {
        var lines: [String] = []
        switch scan.recognitionMode {
        case .off:
            lines.append(loc("Scans werden nur mit dem Datum benannt.", "Scans are named by date only."))
        case .local:
            lines.append(scan.localAvailable
                ? loc("Apples Modell auf diesem Mac schlägt Typ, Absender, Name und Datum vor. Kostenlos, ohne Internet.",
                      "Apple’s model on this Mac suggests type, sender, name and date. Free, no internet.")
                : loc("Lokal ist gerade nicht möglich: ", "Local is not possible right now: ") + scan.localStatus.explanation
                    + loc(" Scans werden dann nur mit dem Datum benannt.", " Scans are then named by date only."))
        case .claude:
            lines.append(scan.claudeAvailable
                ? loc("Claude schlägt Typ, Absender, Name und Datum vor und kann Stapel trennen.",
                      "Claude suggests type, sender, name and date and can split batches.")
                : loc("Dafür fehlt der API-Schlüssel (Einstellungen → Allgemein).", "This needs the API key (Settings → General)."))
        }
        if scan.recognitionMode != .local && !scan.localAvailable {
            lines.append(loc("Lokal (Apple): ", "Local (Apple): ") + scan.localStatus.explanation)
        }
        return lines.joined(separator: " ")
    }

    /// Wann Dokumente den Mac verlassen. Trennen schickt nichts zusätzlich; entscheidend ist die Art der Erkennung.
    private var dataSharingHint: some View {
        let sends = scan.effectiveMode == .claude
        return Label(ScanHints.sharing(scan.effectiveMode), systemImage: sends ? "icloud.and.arrow.up" : "lock")
            .font(.body.weight(.medium))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 8).fill((sends ? Color.blue : Color.green).opacity(0.12)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke((sends ? Color.blue : Color.green).opacity(0.5), lineWidth: 1))
            .padding(.top, 4)
    }
}

/// Ohne Vorschlag: Inhaltserkennung war aus oder hat nicht geklappt. Dann wird mit Scandatum benannt.
struct RecognitionMissing: View {
    @EnvironmentObject private var scan: ScanModel
    let job: ScanJob

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let problem = job.recognitionProblem {
                Text(loc("Hinweis: Inhalt nicht erkannt. \(problem) Der Scan wird mit dem Scandatum benannt.",
                         "Note: content not recognised. \(problem) The scan is named with the scan date."))
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(loc("Ohne Inhaltserkennung: Der Scan wird mit dem Scandatum benannt.",
                         "Without content recognition: the scan is named with the scan date.")).foregroundStyle(.secondary)
            }
            if scan.recognitionAvailable {
                Button((job.recognitionProblem == nil ? loc("Inhalt jetzt erkennen", "Recognise content now")
                                                      : loc("Inhalt erneut erkennen", "Recognise content again"))
                       + (scan.explicitMode == .local ? loc(" (lokal)", " (local)") : " (Claude)")) {
                    scan.recognizeAgain()
                }
                .disabled(scan.isScanning)
            } else if scan.recognitionMode != .claude && scan.claudeAvailable {
                Text(loc("Um den Inhalt mit Claude zu erkennen, wählen Sie bei der Inhaltserkennung „Claude“.",
                         "To recognise the content with Claude, choose “Claude” for content recognition."))
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

extension ScanJob {
    /// Kosten der Inhaltserkennung dieses Scans (Richtwert aus den Antworten).
    var recognitionCost: String? {
        guard let input = inputTokens, input > 0 else { return nil }
        return loc("Erkennung: ", "Recognition: ") + formatCost(UsageLedger.costUSD(input: input, output: outputTokens ?? 0))
    }
}

/// Anleitungen rund ums Scannen, für beide Oberflächen gleich.
enum ScanHints {
    static func split(_ mode: RecognitionMode) -> String {
        switch mode {
        case .claude: loc("Mehrere Schreiben in einem Durchgang werden einzeln abgelegt.",
                          "Several letters scanned in one go are filed separately.")
        case .local: loc("Geht nur mit Claude. Lokal wird alles ein Dokument; mit Schere und „Verbinden“ lässt es sich danach aufteilen.",
                         "Only with Claude. Locally, everything becomes one document; you can split it afterwards with the scissors.")
        case .off: loc("Trennen braucht die Inhaltserkennung mit Claude.", "Splitting needs content recognition with Claude.")
        }
    }

    /// Wann Dokumente den Mac verlassen.
    static func sharing(_ mode: RecognitionMode) -> String {
        switch mode {
        case .claude:
            return loc("Die gescannten Seiten werden zur Erkennung an Anthropic (Claude) gesendet. Mit „Lokal“ oder „Aus“ "
                       + "bleibt alles auf diesem Mac.",
                       "The scanned pages are sent to Anthropic (Claude) for recognition. With “Local” or “Off”, "
                       + "everything stays on this Mac.")
        case .local:
            return loc("Die Erkennung läuft auf diesem Mac. Nichts wird gesendet. Die Qualität der Erkennung ist geringer "
                       + "als bei externen Modellen; bitte Namen vor dem Ablegen kurz prüfen.",
                       "Recognition runs on this Mac. Nothing is sent. Recognition quality is lower than with external "
                       + "models; please check the names briefly before filing.")
        case .off:
            return loc("Die Scans bleiben auf diesem Mac. Nichts wird an Anthropic gesendet.",
                       "The scans stay on this Mac. Nothing is sent to Anthropic.")
        }
    }

    static var slow: String {
        loc("Der Drucker braucht länger als üblich. Das kommt beim Epson gelegentlich vor: Er hält "
                             + "manchmal einige Minuten an, besonders vor dem ersten Blatt, und macht dann von selbst weiter. "
                             + "Bitte warten. Nach 5 Minuten bricht die App ab; bereits übernommene Seiten bleiben "
                             + "erhalten. Dann den Drucker aus- und wieder einschalten.",
                             "The printer is taking longer than usual. This happens with the Epson now and then: it "
                             + "sometimes pauses for a few minutes, especially before the first sheet, and then continues "
                             + "by itself. Please wait. After 5 minutes the app cancels; pages already kept are not lost. "
                             + "Then switch the printer off and on again.")
    }

    static var feederCancel: String {
        loc("„Abbrechen“ beendet die Übernahme. Blätter, die der Drucker danach noch einzieht, werden nicht übernommen.",
                         "“Cancel” stops taking pages. Sheets the printer still feeds afterwards are not kept.")
    }

    static var sortedSheets: String {
        loc("Vorder- und Rückseiten sind blattweise sortiert. Stimmt die Reihenfolge der Rückseiten nicht?",
            "Front and back sides are sorted sheet by sheet. Back sides in the wrong order?")
    }

    static func turnSteps(_ count: Int) -> [String] {
        [count == 1 ? loc("Nehmen Sie das Blatt aus der Ablage des Druckers.", "Take the sheet from the output tray.")
                    : loc("Nehmen Sie die \(count) Blätter aus der Ablage des Druckers.", "Take the \(count) sheets from the output tray."),
         loc("Drehen Sie den Stapel als Ganzes um. Ändern Sie die Reihenfolge nicht.",
             "Turn the whole stack over. Do not change the order."),
         loc("Legen Sie ihn wieder in den Einzug. Die App sortiert die Seiten danach und lässt leere Rückseiten weg.",
             "Put it back in the feeder. The app then sorts the pages and sets blank back sides aside.")]
    }

    static func turnStack(_ count: Int) -> String {
        loc("Nehmen Sie die \(count) Blätter aus der Ablage, drehen Sie den Stapel als Ganzes um "
                         + "(Reihenfolge nicht ändern) und legen Sie ihn wieder in den Einzug. Die App sortiert danach "
                         + "Vorder- und Rückseiten zusammen; leere Rückseiten werden aussortiert.",
                         "Take the \(count) sheets from the output tray, turn the whole stack over (do not change "
                         + "the order) and put it back in the feeder. The app then sorts front and back sides together; "
                         + "blank back sides are set aside.")
    }
}

/// Ein Dokument der Ergebnisliste: Seitenvorschauen mit Trennstellen, Angaben und Dateiname.
struct DocumentCard: View {
    @EnvironmentObject private var scan: ScanModel
    @Environment(\.previewScale) private var previewScale
    @Environment(\.readablePageLabels) private var readable
    let index: Int
    let documents: [DocumentProposal]
    let scanDate: Date
    /// Im neuen Design stehen die Felder im Inspektor.
    var showsFields = true

    private var document: DocumentProposal { documents[index] }
    private var count: Int { documents.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    TypeBadge(code: DocumentTypes.displayCode(document.typeCode))
                    Text(count > 1 ? loc("Dokument \(index + 1) von \(count)", "Document \(index + 1) of \(count)")
                                   : loc("Dokument", "Document")).font(.headline)
                    Text(document.pagesLabel).foregroundStyle(.secondary)
                    Spacer()
                    if document.filedName != nil {
                        Label(loc("Bereits abgelegt", "Already saved"), systemImage: "checkmark.circle").font(.callout)
                    } else if count > 1 {
                        mergeMenu
                    }
                }
                if document.splitConfidence == "niedrig" {
                    Text(loc("Hinweis: Bei diesem Dokument ist die Trennung unsicher. Prüfen Sie, ob die Seiten zusammengehören.",
                             "Note: the split for this document is uncertain. Check whether the pages belong together."))
                        .font(.callout).fixedSize(horizontal: false, vertical: true)
                }
                if document.needsNaming == true {
                    HStack {
                        Text(loc("Hinweis: Die Seiten wurden geändert, die Angaben sind noch die alten.",
                                 "Note: the pages have changed; the details are still the old ones."))
                            .font(.callout)
                        if let mode = scan.renameMode {
                            Button(loc("Neu benennen", "Rename") + (mode == .local ? loc(" (lokal)", " (local)") : " (Claude)")) { scan.renamePending() }
                                .controlSize(.small).disabled(scan.isScanning)
                        }
                    }
                }
                pageStrip
                if showsFields {
                    ProposalEditor(index: index, proposal: document, scanDate: scanDate)
                        .disabled(document.filedName != nil)
                    Divider()
                }
                LabeledContent(loc("Dateiname", "File name")) {
                    FileNameText(name: scan.proposedName(at: index))
                }
        }
        .card()
    }

    /// „Verbinden mit …“: das Dokument mit einem beliebigen anderen zusammenführen, auch über andere hinweg.
    private var mergeMenu: some View {
        Menu(loc("Verbinden mit …", "Join with …")) {
            ForEach(Array(documents.enumerated()), id: \.element.firstPage) { other, candidate in
                if other != index {
                    Button(loc("Dokument", "Document") + " \(other + 1): \(summary(candidate)) (\(candidate.pagesLabel))") {
                        scan.mergeDocument(index, with: other)
                    }
                    .disabled(candidate.filedName != nil)
                }
            }
        }
        .fixedSize()
        .controlSize(.small)
        .disabled(scan.isScanning)
        .help(loc("Gehören Seiten zusammen, die im Stapel nicht nebeneinander lagen, verbinden Sie die Dokumente hier.",
                  "If pages belong together that were not next to each other in the batch, join the documents here."))
    }

    private func summary(_ p: DocumentProposal) -> String {
        let parts = [DocumentTypes.displayCode(p.typeCode), p.sender, p.title].filter { !$0.isEmpty }
        return parts.joined(separator: " ")
    }

    /// Seiten des Dokuments nebeneinander; zwischen zwei Seiten lässt sich ein neues Dokument beginnen.
    private var pageStrip: some View {
        let pages = scan.pages(of: document)
        let numbers = document.pages
        return ScrollView(.horizontal) {
            HStack(alignment: .center, spacing: 6) {
                ForEach(Array(pages.enumerated()), id: \.element.file) { offset, page in
                    if offset > 0 {
                        Button {
                            scan.splitDocument(atPage: numbers[offset])
                        } label: {
                            Image(systemName: "scissors")
                        }
                        .help(loc("Hier trennen: Ab Seite \(numbers[offset]) beginnt ein neues Dokument",
                                  "Split here: a new document starts at page \(numbers[offset])"))
                        .accessibilityLabel(loc("Vor Seite \(numbers[offset]) trennen", "Split before page \(numbers[offset])"))
                        .buttonStyle(.borderless)
                        .disabled(scan.isScanning || document.filedName != nil)
                    }
                    VStack(spacing: 4) {
                        PagePreview(page: page, width: 70 * previewScale)
                        Text(loc("S.", "p.") + " \(numbers.indices.contains(offset) ? numbers[offset] : 0)").font(readable ? .callout : .caption2)
                    }
                }
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
        }
    }
}

/// Seitenübersicht. Aussortierte Seiten sind blass, durchgestrichen beschriftet und lassen sich zurückholen.
struct PageGrid: View {
    @EnvironmentObject private var scan: ScanModel
    let job: ScanJob

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 14)], spacing: 14) {
                ForEach(Array(job.pages.enumerated()), id: \.element.file) { index, page in
                    PageCell(job: job, index: index, page: page)
                }
            }
            .padding(4)
        }
        .frame(minHeight: 220)
    }
}

/// Eine Seite der Übersicht mit Nummer, Herkunft und „Weglassen“.
struct PageCell: View {
    @EnvironmentObject private var scan: ScanModel
    @Environment(\.previewScale) private var previewScale
    @Environment(\.readablePageLabels) private var readable
    let job: ScanJob
    let index: Int
    let page: ScanPage

    var body: some View {
        VStack(spacing: 4) {
            PagePreview(page: page, width: 110 * previewScale, dimmed: page.excluded)
            Text(loc("Seite", "Page") + " \(index + 1)" + (page.source == .feeder ? loc(" · Einzug", " · feeder")
                                                          : page.source == .file ? loc(" · Datei", " · file") : ""))
                .font(readable ? .callout : .caption)
            if let name = page.importedFrom {
                Label(name, systemImage: page.original != nil ? "doc.text" : "photo")
                    .font(readable ? .callout : .caption2).foregroundStyle(readable ? .primary : .secondary)
                    .lineLimit(1).truncationMode(.middle)
                    .frame(maxWidth: 120 * previewScale)
                    .help(page.original != nil
                          ? loc("PDF-Seite mit eigenem Text – wird unverändert übernommen", "PDF page with its own text – kept unchanged")
                          : loc("Wird wie ein Scan verarbeitet", "Processed like a scan"))
            }
            if page.excluded {
                Text(page.isSeparator == true ? loc("Trennblatt – aussortiert", "separator sheet – set aside")
                     : (page.looksBlank ? loc("leer – aussortiert", "blank – set aside")
                                        : loc("aussortiert", "set aside"))).font(readable ? .callout : .caption2)
                    .multilineTextAlignment(.center)
                Button(loc("Doch übernehmen", "Keep after all")) { scan.toggleExcluded(pageIndex: index) }
                    .accessibilityLabel(loc("Seite \(index + 1) doch übernehmen", "Keep page \(index + 1) after all"))
                    .controlSize(.small).disabled(scan.isScanning || job.state != .scanning)
            } else {
                Button(loc("Weglassen", "Leave out")) { scan.toggleExcluded(pageIndex: index) }
                    .accessibilityLabel(loc("Seite \(index + 1) weglassen", "Leave out page \(index + 1)"))
                    .controlSize(.small).disabled(scan.isScanning || job.state != .scanning)
            }
        }
    }
}

/// Seitenvorschau. Ist sie größer als die Miniatur, wird ein schärferes Bild nachgeladen.
struct PagePreview: View {
    @EnvironmentObject private var scan: ScanModel
    @Environment(\.displayScale) private var displayScale
    let page: ScanPage
    let width: CGFloat
    var dimmed = false
    @State private var sharp: NSImage?

    private var pixels: Int { Int(width * 1.414 * displayScale) }

    var body: some View {
        PageThumbnail(image: sharp ?? scan.thumbnail(for: page), width: width, dimmed: dimmed)
            // Nummer und Stand der Seite stehen als Text darunter.
            .accessibilityHidden(true)
            .task(id: pixels) {
                guard pixels > Thumbnails.standardPixelSize, let job = scan.job else { sharp = nil; return }
                let url = scan.store.pageURL(job, page), size = pixels
                let image = await Task.detached(priority: .userInitiated) { Thumbnails.make(url: url, maxPixelSize: size) }.value
                guard !Task.isCancelled, let image else { return }
                sharp = NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
            }
    }
}

extension EnvironmentValues {
    /// Vergrößerung der Seitenvorschauen; die bisherige Oberfläche zeigt sie immer in Grundgröße.
    @Entry var previewScale: CGFloat = 1
    /// Größere Beschriftung an den Seiten, nur im neuen Design.
    @Entry var readablePageLabels = false
}

/// Hinweis mit Text, nie nur über Farbe.
struct NoticeView: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle")
            Text(loc("Hinweis: ", "Note: ") + text).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.14)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.orange.opacity(0.45), lineWidth: 1))
    }
}

/// Felder eines Dokuments: Typ, Absender, Bezeichnung, Datum. Jede Änderung wird sofort gespeichert.
private struct ProposalEditor: View {
    @EnvironmentObject private var scan: ScanModel
    let index: Int
    let proposal: DocumentProposal
    let scanDate: Date

    var body: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                Text(loc("Typ", "Type")).foregroundStyle(.secondary)
                Picker(loc("Typ", "Type"), selection: Binding(
                    get: { proposal.typeCode },
                    set: { code in scan.updateProposal(at: index) { $0.typeCode = code } })) {
                    ForEach(scan.typeCatalog) { type in
                        Text("\(DocumentTypes.displayCode(type.code)) – \(type.isBuiltIn ? DocumentTypes.displayTitle(type) : type.hint)")
                            .tag(type.code)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 360, alignment: .leading)
            }
            GridRow {
                Text(loc("Von", "From")).foregroundStyle(.secondary)
                TextField(loc("Absender", "Sender"), text: Binding(
                    get: { proposal.sender },
                    set: { value in scan.updateProposal(at: index) { $0.sender = value } }))
            }
            GridRow {
                Text(loc("Name", "Name")).foregroundStyle(.secondary)
                TextField(loc("Kurzbezeichnung, z. B. Stromrechnung", "Short description, e.g. Electricity bill"), text: Binding(
                    get: { proposal.title },
                    set: { value in scan.updateProposal(at: index) { $0.title = value } }))
            }
            GridRow {
                Text(loc("Datum", "Date")).foregroundStyle(.secondary)
                HStack {
                    DatePicker(loc("Datum", "Date"), selection: Binding(
                        get: { proposal.documentDate ?? scanDate },
                        set: { value in scan.updateProposal(at: index) { $0.documentDate = value; $0.dateKind = "manuell" } }),
                               displayedComponents: .date)
                        .labelsHidden()
                    Text(proposal.dateSource).font(.caption).foregroundStyle(.secondary)
                    if proposal.documentDate != nil && proposal.dateKind == "manuell" {
                        Button(loc("Scandatum", "Scan date")) { scan.updateProposal(at: index) { $0.documentDate = nil; $0.dateKind = nil } }
                            .controlSize(.small)
                    }
                }
            }
        }
    }
}

extension DocumentProposal {
    /// Woher das Datum stammt.
    var dateSource: String {
        guard documentDate != nil else {
            return loc("Scandatum – kein Dokumentdatum erkannt", "Scan date – no document date found")
        }
        switch dateKind {
        case "manuell": return loc("von Ihnen geändert", "changed by you")
        case let kind?: return Self.dateKindNames[kind].map { loc(kind, $0) } ?? kind
        case nil: return loc("Dokumentdatum", "Document date")
        }
    }

    /// Die Datumsarten kommen von Claude auf Deutsch (feste Liste); hier die englische Anzeige.
    private static let dateKindNames = [
        "Rechnungsdatum": "Invoice date", "Briefdatum": "Letter date",
        "Befunddatum": "Report date", "Ausstellungsdatum": "Date of issue",
    ]
}
