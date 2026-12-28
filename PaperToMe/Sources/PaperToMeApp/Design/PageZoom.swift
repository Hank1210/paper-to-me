import Foundation
import Observation

/// Größe der Seitenvorschauen in festen Stufen; die Wahl wird gemerkt.
@MainActor @Observable
final class PageZoom {
    static let steps: [Double] = [0.75, 1, 1.5, 2, 3]
    private static let key = "previewZoom"
    private let defaults: UserDefaults

    private(set) var scale: Double { didSet { defaults.set(scale, forKey: Self.key) } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.double(forKey: Self.key)
        scale = Self.steps.contains(saved) ? saved : 1
    }

    var canZoomIn: Bool { scale < Self.steps.last! }
    var canZoomOut: Bool { scale > Self.steps.first! }
    func zoomIn() { scale = Self.steps.first { $0 > scale } ?? scale }
    func zoomOut() { scale = Self.steps.last { $0 < scale } ?? scale }
}
