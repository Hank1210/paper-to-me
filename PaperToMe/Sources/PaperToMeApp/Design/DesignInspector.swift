import DocKit
import ScanCore
import SwiftUI

/// Rechte Spalte: Angaben zum gewählten Dokument und die Einstellungen für Erkennung, Stapel, Scannen und Ablage.
struct DesignInspector: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scan: ScanModel
    /// Index des gewählten Dokuments, `nil` ohne Ergebnis.
    let selected: Int?

    var body: some View {
        Form {
            if let selected, let job = scan.job, scan.proposals.indices.contains(selected) {
                let count = scan.proposals.count, document = scan.proposals[selected]
                Section(count > 1 ? loc("Dokument \(selected + 1) von \(count)", "Document \(selected + 1) of \(count)")
                                  : loc("Dokument", "Document")) {
                    DocumentFields(index: selected, document: document, scanDate: job.createdAt)
                        .disabled(document.filedName != nil || scan.isScanning)
                        // Eingabefelder nicht von einem Dokument zum nächsten mitnehmen.
                        .id(document.firstPage)
                }
            }
            recognition
            Section(loc("Stapel", "Batch")) {
                Toggle(loc("In Dokumente trennen", "Split into documents"), isOn: $scan.splitBatch)
                    .disabled(scan.effectiveMode != .claude)
                note(ScanHints.split(scan.effectiveMode))
                if scan.effectiveSplit {
                    note(loc("Bei schwierigen Stapeln hilft ein Trennblatt zwischen den Dokumenten.",
                             "For difficult batches, a separator sheet between the documents helps."))
                    Button(loc("Trennblatt drucken …", "Print Separator Sheet…")) { scan.openSeparatorSheet() }
                }
            }
            Section(loc("Scannen", "Scanning")) { ScanSettingsFields(narrow: true).disabled(scan.isScanning) }
            storage
        }
        .formStyle(.grouped)
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.callout).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Inhaltserkennung

    /// Untereinander statt als Segment-Schalter: So lassen sich einzelne Arten sperren, und der Grund steht direkt dabei.
    private var recognition: some View {
        Section(loc("Inhaltserkennung", "Content Recognition")) {
            ForEach(RecognitionMode.allCases, id: \.self) { mode in
                let chosen = scan.recognitionMode == mode, available = scan.isAvailable(mode)
                VStack(alignment: .leading, spacing: 2) {
                    Button { scan.recognitionMode = mode } label: {
                        HStack(alignment: .firstTextBaseline, spacing: ToMeTokens.spacing) {
                            Image(systemName: chosen ? "largecircle.fill.circle" : "circle").frame(width: 16)
                                .foregroundStyle(chosen && available ? Color.accentColor : Color.secondary)
                            Text(mode.label).fontWeight(chosen ? .semibold : .regular)
                                .foregroundStyle(available ? Color.primary : Color.secondary)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!available || scan.isScanning)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                    .accessibilityHint(available ? "" : detail(mode))
                    // Außerhalb des Knopfs, damit der Grund einer Sperre nicht mit ausgegraut wird.
                    if chosen || !available { note(detail(mode)).padding(.leading, 16 + ToMeTokens.spacing) }
                }
            }
            // Was das für die Seiten heißt; kurz steht es immer in der Statusleiste.
            Label { Text(ScanHints.sharing(scan.effectiveMode)).fixedSize(horizontal: false, vertical: true) } icon: {
                Image(systemName: scan.effectiveMode == .claude ? "icloud.and.arrow.up" : "lock").foregroundStyle(.primary)
            }
        }
    }

    private func detail(_ mode: RecognitionMode) -> String {
        switch mode {
        case .off: loc("Scans werden nur mit dem Datum benannt.", "Scans are named by date only.")
        case .local: scan.localAvailable
            ? loc("Schlägt Typ, Absender, Name und Datum vor. Kostenlos, ohne Internet.",
                  "Suggests type, sender, name and date. Free, no internet.")
            : scan.localStatus.explanation
        case .claude: scan.claudeAvailable
            ? loc("Schlägt Typ, Absender, Name und Datum vor und kann Stapel trennen.",
                  "Suggests type, sender, name and date and can split batches.")
            : loc("Dafür fehlt der API-Schlüssel (Einstellungen → Allgemein).", "This needs the API key (Settings → General).")
        }
    }

    // MARK: Ablage

    private var storage: some View {
        Section(loc("Ablage", "Storage")) {
            Label { Text(verbatim: path).lineLimit(3).truncationMode(.middle).textSelection(.enabled) } icon: {
                Image(systemName: "folder").foregroundStyle(.primary)
            }
            .help(path)
            if !model.folderReady && !model.folderMessage.isEmpty { note(model.folderMessage) }
            Button(loc("Anderen Ordner wählen …", "Choose Another Folder…")) { model.chooseStorageFolder() }
                .disabled(scan.isScanning)
            Button(loc("Im Finder zeigen", "Show in Finder")) { model.revealStorageFolder() }.disabled(!model.folderReady)
        }
    }

    private var path: String { (model.storageFolder.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath }
}

/// Typ, Absender, Bezeichnung und Datum eines Dokuments. Jede Änderung wird sofort gespeichert.
struct DocumentFields: View {
    @EnvironmentObject private var scan: ScanModel
    let index: Int
    let document: DocumentProposal
    let scanDate: Date

    var body: some View {
        stacked(loc("Typ", "Type")) { title in
            Picker(title, selection: field(\.typeCode)) {
                ForEach(scan.typeCatalog) { type in
                    Text("\(DocumentTypes.displayCode(type.code)) – \(type.isBuiltIn ? DocumentTypes.displayTitle(type) : type.hint)")
                        .tag(type.code)
                }
            }
        }
        stacked(loc("Von", "From")) { title in
            TextField(title, text: field(\.sender), prompt: Text(loc("Absender", "Sender"))).textFieldStyle(.roundedBorder)
        }
        stacked(loc("Name", "Name")) { title in
            TextField(title, text: field(\.title), prompt: Text(loc("z. B. Stromrechnung", "e.g. Electricity bill")))
                .textFieldStyle(.roundedBorder)
        }
        stacked(loc("Datum", "Date")) { title in
            HStack {
                DatePicker(title, selection: Binding(
                    get: { document.documentDate ?? scanDate },
                    set: { value in scan.updateProposal(at: index) { $0.documentDate = value; $0.dateKind = "manuell" } }),
                           displayedComponents: .date)
                if document.documentDate != nil && document.dateKind == "manuell" {
                    Button(loc("Scandatum", "Scan date")) {
                        scan.updateProposal(at: index) { $0.documentDate = nil; $0.dateKind = nil }
                    }
                    .controlSize(.small)
                }
            }
            Text(document.dateSource).font(.callout)
        }
    }

    private func field(_ path: WritableKeyPath<DocumentProposal, String>) -> Binding<String> {
        Binding(get: { document[keyPath: path] }, set: { value in scan.updateProposal(at: index) { $0[keyPath: path] = value } })
    }

    /// Beschriftung über dem Feld: Nebeneinander bliebe in der schmalen Spalte zu wenig Platz zum Tippen.
    private func stacked(_ title: String, @ViewBuilder field: (String) -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.callout.weight(.medium)).accessibilityHidden(true)
            field(title).labelsHidden()
        }
    }
}
