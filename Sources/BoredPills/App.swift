import SwiftUI

@main
struct BoredPillsApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @StateObject private var hider = Hider()
    @AppStorage("showInMenuBar") private var showInMenuBar = true

    init() {
        assert(Hider.bundleID(fromIdentityKey: "bundle:com.pais.handy") == "com.pais.handy")
        assert(Hider.bundleID(fromIdentityKey: "path:/usr/bin/x") == nil)
    }

    var body: some Scene {
        MenuBarExtra(isInserted: $showInMenuBar) {
            PanelView().environmentObject(hider)
        } label: {
            Image(systemName: hider.hasFullDiskAccess ? "eye.slash" : "exclamationmark.triangle")
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Opening the app again (Finder, Spotlight) brings the hidden menu bar icon back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        UserDefaults.standard.set(true, forKey: "showInMenuBar")
        return false
    }
}

struct PanelView: View {
    @EnvironmentObject private var hider: Hider
    @AppStorage("showInMenuBar") private var showInMenuBar = true
    private var language: Binding<String> {
        Binding(get: {
            UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")?["AppleLanguages"]
                .flatMap { ($0 as? [String])?.first } ?? "system"
        }, set: relaunch(language:))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if !hider.hasFullDiskAccess { accessWarning }

            card {
                toggleRow("Protection Override", subtitle: "Swaps the “System & App Protection Override” pill for a small icon",
                          symbol: "hand.raised.slash", isOn: $hider.hideBypass)
                Divider()
                toggleRow("Remove the icon too", subtitle: IconRemover.available ? "Uses a part of macOS 27 that is not public. Apps outside the Applications folder lose their menu bar icons while this is on." : "Needs macOS 27 and BoredPills in the Applications folder.",
                          symbol: "eye.slash", isOn: $hider.removeIcon)
                    .disabled(!hider.hideBypass || !IconRemover.available)
            }

            card {
                toggleRow("Launch at login", subtitle: nil, symbol: "power", isOn: $hider.launchAtLogin)
                Divider()
                toggleRow("Hide menu bar icon", subtitle: "Keeps running in the background. Open BoredPills again to bring the icon back.",
                          symbol: "menubar.rectangle", isOn: Binding(get: { !showInMenuBar }, set: { showInMenuBar = !$0 }))
                Divider()
                HStack(spacing: 10) {
                    Image(systemName: "globe").font(.system(size: 15)).frame(width: 22).foregroundStyle(.secondary)
                    Text("Language")
                    Spacer()
                    Picker("Language", selection: language) {
                        Text("System").tag("system")
                        Text(verbatim: "English").tag("en")
                        Text(verbatim: "Polski").tag("pl")
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }

            HStack {
                Text(verbatim: "v\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")")
                    .font(.caption).foregroundStyle(.tertiary)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
                    .buttonStyle(.borderless)
                    .keyboardShortcut("q")
            }
        }
        .padding(14)
        .frame(width: 320)
    }

    /// AppleLanguages is read once at launch, so a language change restarts the app.
    private func relaunch(language: String) {
        if language == "system" {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.set([language], forKey: "AppleLanguages")
        }
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: config) { app, _ in
            if app != nil { DispatchQueue.main.async { NSApp.terminate(nil) } }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "eye.slash.circle.fill")
                .font(.system(size: 28))
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: "BoredPills").font(.headline)
                Text("Keeps the system pill out of your menu bar").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var accessWarning: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Full Disk Access needed", systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.orange)
            Text("macOS protects the accessibility settings. Add BoredPills in Privacy & Security, then reopen the app.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open Settings") { Hider.openFullDiskAccessSettings() }
                .controlSize(.small)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.12), in: .rect(cornerRadius: 10))
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8, content: content)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))
    }

    private func toggleRow(_ title: LocalizedStringKey, subtitle: LocalizedStringKey?, symbol: String,
                           isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 15))
                    .frame(width: 22)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.body)
                    if let subtitle {
                        Text(subtitle).font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
    }
}
