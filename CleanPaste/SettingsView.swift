import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @AppStorage("stripTrackingParams") private var stripTrackingParams: Bool = true
    @State private var launchAtLogin: Bool = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Toggle("Launch at login", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { _, newValue in
                    do {
                        if newValue {
                            try SMAppService.mainApp.register()
                        } else {
                            try SMAppService.mainApp.unregister()
                        }
                    } catch {
                        // Revert the toggle on failure
                        launchAtLogin = SMAppService.mainApp.status == .enabled
                    }
                }

            Toggle("Strip URL tracking parameters", isOn: $stripTrackingParams)

            Divider()

            HStack {
                Text("Clean Paste")
                    .font(.headline)
                Spacer()
                Link("GitHub", destination: URL(string: "https://github.com/isabel-dlai/clean-paste")!)
            }
        }
        .formStyle(.grouped)
        .frame(width: 350)
        .fixedSize()
    }
}
