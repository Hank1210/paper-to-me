import Foundation
import Observation

/// Was sich das Fenster-Gerüst merkt: ob das neue Design an ist und welche Bereiche sichtbar sind.
@MainActor @Observable
final class ToMeShellState {
    /// Neues Design, seit 1.0.0 Standard. Wer es ausgeschaltet hat, behält das; `-toMeNewDesign NO` schaltet es beim Start aus.
    var usesNewDesign: Bool { didSet { defaults.set(usesNewDesign, forKey: Key.newDesign) } }
    var showsSidebar: Bool { didSet { defaults.set(showsSidebar, forKey: Key.sidebar) } }
    var showsInspector: Bool { didSet { defaults.set(showsInspector, forKey: Key.inspector) } }

    enum Key {
        static let newDesign = "toMeNewDesign"
        static let sidebar = "toMeShowsSidebar"
        static let inspector = "toMeShowsInspector"
    }

    /// Unter dieser Kennung merkt sich macOS die angepasste Toolbar. Je Prozess darf es nur ein Fenster damit geben,
    /// sonst gleicht macOS die Toolbars ab und stürzt dabei ab. Tests öffnen viele und vergeben je eine eigene.
    var toolbarID = "main"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // `bool(forKey:)` versteht auch das „YES“ eines Startparameters.
        usesNewDesign = defaults.object(forKey: Key.newDesign) == nil || defaults.bool(forKey: Key.newDesign)
        showsSidebar = defaults.object(forKey: Key.sidebar) == nil || defaults.bool(forKey: Key.sidebar)
        showsInspector = defaults.object(forKey: Key.inspector) == nil || defaults.bool(forKey: Key.inspector)
    }
}
