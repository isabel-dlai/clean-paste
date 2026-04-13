import SwiftUI

@main
struct CleanPasteApp: App {
    @StateObject private var clipboardMonitor = ClipboardMonitor()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(clipboardMonitor: clipboardMonitor)
        } label: {
            Image(systemName: clipboardMonitor.isEnabled ? "doc.on.clipboard" : "doc.on.clipboard.fill")
        }

        Settings {
            SettingsView()
        }
    }
}

struct MenuBarView: View {
    @ObservedObject var clipboardMonitor: ClipboardMonitor

    var body: some View {
        Toggle("Enabled", isOn: $clipboardMonitor.isEnabled)
            .toggleStyle(.checkbox)

        Divider()

        Button("Settings\u{2026}") {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
            NSApp.activate(ignoringOtherApps: true)
        }
        .keyboardShortcut(",", modifiers: .command)

        Button("About Clean Paste") {
            NSApp.activate(ignoringOtherApps: true)
            NSApp.orderFrontStandardAboutPanel(options: [
                .applicationName: "Clean Paste",
                .applicationVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0",
            ])
        }

        Divider()

        Button("Quit") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q", modifiers: .command)
    }
}
