import DocKit
import Foundation

/// Gemerkte Sprachwahl. Ohne Wahl gilt die erste bevorzugte Sprache von macOS: Deutsch oder sonst Englisch.
struct LanguageStore {
    private static let key = "language"
    /// Danach richtet sich macOS beim nächsten Start: Menüleiste, Dialoge und Datumsformat.
    private static let systemKey = "AppleLanguages"
    private static let cleanedKey = "languageFollowsSystem"
    let defaults: UserDefaults

    /// Die gewählte Sprache, `nil` für „Wie System“.
    var choice: AppLanguage? { defaults.string(forKey: Self.key).flatMap(AppLanguage.init(rawValue:)) }

    func choose(_ language: AppLanguage?) {
        if let language {
            defaults.set(language.rawValue, forKey: Self.key)
            defaults.set([language.rawValue], forKey: Self.systemKey)
        } else {
            defaults.removeObject(forKey: Self.key)
            defaults.removeObject(forKey: Self.systemKey)
        }
        apply()
    }

    /// Beim Start aufrufen. Frühere Versionen schrieben auch ohne Wahl die Sprache des ersten Starts fest; dieser
    /// Eintrag wird einmal entfernt. Später kann er aus den Systemeinstellungen stammen (Sprache je App) und bleibt.
    func start() {
        if !defaults.bool(forKey: Self.cleanedKey) {
            if choice == nil { defaults.removeObject(forKey: Self.systemKey) }
            defaults.set(true, forKey: Self.cleanedKey)
        }
        apply()
    }

    private func apply() {
        Localization.current = choice
            ?? .systemDefault(preferred: defaults.stringArray(forKey: Self.systemKey) ?? Locale.preferredLanguages)
    }
}
