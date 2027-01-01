import DocKit
import ScanCore
import SwiftUI
import ToMeKit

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
                // Die gewählte Art als weiße Fläche mit schwarzer Schrift, wie in Conv to me; grau, wenn sie gerade nicht geht.
                let filled = chosen && available
                VStack(alignment: .leading, spacing: 6) {
                    Button { scan.recognitionMode = mode } label: {
                        HStack(alignment: .firstTextBaseline, spacing: ToMeTokens.spacing) {
                            Image(systemName: chosen ? "checkmark.circle.fill" : "circle").frame(width: 16)
                                .foregroundStyle(filled ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.foreground))
                            Text(mode.label).font(chosen ? .title3.weight(.semibold) : .body)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    // Die gewählte Art nicht sperren: Sie würde beim Scannen ausgegraut.
                    .disabled(!chosen && (!available || scan.isScanning))
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                    .accessibilityHint(available ? "" : detail(mode))
                    // Außerhalb des Knopfs, damit der Grund einer Sperre nicht mit ausgegraut wird.
                    if chosen || !available { hint(detail(mode)) }
                    // Was das für die Seiten heißt; kurz steht es immer in der Statusleiste.
                    if chosen {
                        Label {
                            Text(ScanHints.sharing(scan.effectiveMode)).fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: scan.effectiveMode == .claude ? "icloud.and.arrow.up" : "lock").frame(width: 16)
                        }
                        .labelStyle(HintLabelStyle())
                    }
                }
                .foregroundStyle(filled ? Color.black : Color.primary)
                .padding(chosen ? 10 : 0)
                .background {
                    if chosen {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(filled ? Color.white : Color.primary.opacity(0.1))
                            // Im hellen Modus ist die Umgebung fast weiß; der Rahmen macht die Auswahl deutlich.
                            .overlay { if filled { RoundedRectangle(cornerRadius: 8).strokeBorder(Color.accentColor, lineWidth: 2) } }
                    }
                }
            }
        }
    }

    private func hint(_ text: String) -> some View {
        Text(text).fixedSize(horizontal: false, vertical: true).padding(.leading, 16 + ToMeTokens.spacing)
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

/// Symbol und Text auf derselben Einrückung wie die Auswahl darüber.
private struct HintLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: ToMeTokens.spacing) { configuration.icon; configuration.title }
    }
}

/// Getönte Fläche mit Rahmen für die Angaben, aus denen der Dateiname entsteht; grau, wenn schon abgelegt.
struct NameFieldsPanel<Content: View>: View {
    var open = true
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(open ? loc("Daraus entsteht der Dateiname", "These make up the file name")
                       : loc("Bereits abgelegt", "Already saved"),
                  systemImage: open ? "character.cursor.ibeam" : "checkmark.circle")
                .font(.headline)
            content
        }
        .controlSize(.large)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background((open ? Color.accentColor : Color.primary).opacity(open ? 0.14 : 0.06), in: RoundedRectangle(cornerRadius: 10))
        .overlay { if open { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.accentColor, lineWidth: 2) } }
    }
}

/// Typ, Absender, Bezeichnung und Datum eines Dokuments. Jede Änderung wird sofort gespeichert.
struct DocumentFields: View {
    @EnvironmentObject private var scan: ScanModel
    let index: Int
    let document: DocumentProposal
    let scanDate: Date

    var body: some View {
        // Eigene getönte Fläche, passend zum Rahmen des gewählten Dokuments: Hier wird der Dateiname gemacht.
        NameFieldsPanel(open: document.filedName == nil) {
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
                Text(document.dateSource).font(.callout).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func field(_ path: WritableKeyPath<DocumentProposal, String>) -> Binding<String> {
        Binding(get: { document[keyPath: path] }, set: { value in scan.updateProposal(at: index) { $0[keyPath: path] = value } })
    }

    /// Beschriftung über dem Feld: Nebeneinander bliebe in der schmalen Spalte zu wenig Platz zum Tippen.
    private func stacked(_ title: String, @ViewBuilder field: (String) -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).fontWeight(.semibold).accessibilityHidden(true)
            field(title).labelsHidden()
        }
    }
}
