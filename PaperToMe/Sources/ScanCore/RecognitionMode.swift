import DocKit
import Foundation

/// Womit der Inhalt erkannt wird (M7).
public enum RecognitionMode: String, CaseIterable, Sendable {
    case off, local, claude

    public var label: String {
        switch self {
        case .off: return loc("Aus", "Off")
        case .local: return loc("Lokal (Apple)", "Local (Apple)")
        case .claude: return "Claude"
        }
    }

    /// Die Art beim ersten Start mit dieser Version; danach gilt nur noch die gespeicherte Wahl. Lokal ist der Standard,
    /// auf einem Mac ohne Apples Modell „Aus“. Claude gilt nur für alle, die es schon benutzt haben.
    /// `legacySwitch`: der frühere Schalter „Inhalt erkennen“. `usesClaude`: eingerichtet und mit Schlüssel.
    public static func initial(legacySwitch: Bool?, usesClaude: Bool, localStatus: LocalModelStatus) -> RecognitionMode {
        if legacySwitch == false { return .off }
        if usesClaude { return .claude }
        switch localStatus {
        // Wird das Modell noch geladen, geht „Lokal“ von selbst, sobald es da ist.
        case .available, .modelNotReady: return .local
        case .needsMacOS27, .appleIntelligenceOff, .deviceNotEligible: return .off
        }
    }

    /// Für ausdrückliche Aktionen („Inhalt jetzt erkennen“, „Neu benennen“): die gewählte Art, bei „Aus“ nur lokal.
    /// Claude gibt es nur, wenn es gewählt ist.
    public static func explicit(selected: RecognitionMode, localAvailable: Bool, claudeAvailable: Bool) -> RecognitionMode? {
        switch selected {
        case .claude: return claudeAvailable ? .claude : nil
        case .local: return localAvailable ? .local : nil
        case .off: return localAvailable ? .local : nil
        }
    }

    /// Womit geänderte Dokumente neu benannt werden; `nil` = gar nicht. Bei „Aus“ geschieht nichts von selbst
    /// (`automatic`, nach Trennen und Verbinden), nur auf ausdrücklichen Wunsch.
    /// Lokal erkannte Scans werden lokal neu benannt, nie über Claude.
    public static func forRenaming(selected: RecognitionMode, automatic: Bool, recognizedLocally: Bool,
                                   localAvailable: Bool, claudeAvailable: Bool) -> RecognitionMode? {
        if automatic && selected == .off { return nil }
        if recognizedLocally { return localAvailable ? .local : nil }
        return explicit(selected: selected, localAvailable: localAvailable, claudeAvailable: claudeAvailable)
    }
}
