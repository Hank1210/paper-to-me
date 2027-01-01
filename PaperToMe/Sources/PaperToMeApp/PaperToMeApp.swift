import AppKit
import DocKit
import ScanCore
import SwiftUI
import ToMeKit

@main
struct PaperToMeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model: AppModel
    @StateObject private var scan: ScanModel
    @State private var shell = ToMeShellState()
    @State private var zoom = PageZoom()
    @State private var family = ToMeFamily()

    init() {
        AnthropicSession.removeOldCache(in: AnthropicSession.defaultCacheFolder)
        let model = AppModel()
        _model = StateObject(wrappedValue: model)
        _scan = StateObject(wrappedValue: ScanModel(app: model))
    }

    var body: some Scene {
        Window("Paper to me", id: "main") {
            RootView(shell: shell, zoom: zoom)
                .environmentObject(model)
                .environmentObject(scan)
                .onAppear {
                    model.launch()
                    scan.resumeOpenJob()
                }
        }
        .windowResizability(.contentMinSize)
        .commands {
            // Genau ein Hauptfenster.
            CommandGroup(replacing: .newItem) { ScanCommands(shell: shell) }
            CommandGroup(after: .sidebar) { ShellCommands(shell: shell, zoom: zoom) }
            CommandMenu(loc("to-me-Familie", "to-me Family")) {
                ToMeFamilyMenu(family: family, learnMore: loc("Mehr erfahren", "Learn More"))
            }
        }

        Settings {
            SettingsView(shell: shell)
                .environmentObject(model)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
