import AppKit
import ServiceManagement

/// Hides two macOS 27 menu bar pills:
/// - "System & App Protection Override" (AXVisualSupportAgent): every app the indicator has seen is added to
///   `APIUsageLiveActivityHiddenClients`; with all active sources hidden the agent shows a plain menu extra instead.
/// - Now Playing (MediaRemoteUIService): the process that draws the pill is terminated whenever it starts.
@MainActor
final class Hider: ObservableObject {
    private static let domain = "com.apple.universalaccess" as CFString
    private static let hiddenKey = "APIUsageLiveActivityHiddenClients" as CFString
    private static let stateKey = "DisplayInUseState" as CFString
    private static let reloadNote = "com.apple.accessibility.api-usage.live-activity-hidden-clients.changed"
    private static let playerBundleID = "com.apple.MediaRemoteUIService"

    @Published var hideBypass: Bool {
        didSet { UserDefaults.standard.set(hideBypass, forKey: "hideBypass"); hideBypass ? syncBypass() : restoreBypass() }
    }
    @Published var hidePlayer: Bool {
        didSet { UserDefaults.standard.set(hidePlayer, forKey: "hidePlayer"); applyPlayer() }
    }
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled {
        didSet { setLaunchAtLogin() }
    }
    @Published private(set) var hasFullDiskAccess = false

    private var timer: Timer?
    private var playerObservation: NSKeyValueObservation?

    init() {
        UserDefaults.standard.register(defaults: ["hideBypass": true, "hidePlayer": false])
        hideBypass = UserDefaults.standard.bool(forKey: "hideBypass")
        hidePlayer = UserDefaults.standard.bool(forKey: "hidePlayer")
        refresh()
        applyPlayer()
        // shortcut: polling every 3 s instead of watching the prefs file (cfprefsd replaces it atomically), fine for one tiny read.
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func refresh() {
        // Assign only on change: every @Published write redraws the panel.
        let access = FileHandle(forReadingAtPath: "/Library/Application Support/com.apple.TCC/TCC.db") != nil
        if access != hasFullDiskAccess { hasFullDiskAccess = access }
        if hideBypass { syncBypass() }
    }

    // MARK: bypass pill

    /// "bundle:com.example.app" -> "com.example.app"; other identity kinds (bare binaries) are skipped.
    nonisolated static func bundleID(fromIdentityKey key: String?) -> String? {
        guard let key, key.hasPrefix("bundle:") else { return nil }
        return String(key.dropFirst("bundle:".count))
    }

    /// Apps recorded by the indicator: tap clients and usage sources.
    private func seenBundleIDs() -> Set<String> {
        guard let data = CFPreferencesCopyAppValue(Self.stateKey, Self.domain) as? Data,
              let state = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
        else { return [] }
        let clients = (state["clients"] as? [[String: Any]] ?? []).map { $0["client"] as? [String: Any] }
        let sources = (state["usage"] as? [[String: Any]] ?? []).map { $0["source"] as? [String: Any] }
        return Set((clients + sources).compactMap { Self.bundleID(fromIdentityKey: $0?["identityKey"] as? String) })
    }

    private func syncBypass() {
        CFPreferencesAppSynchronize(Self.domain)  // drop the cached copy, the agent writes this domain all the time
        let current = Set(CFPreferencesCopyAppValue(Self.hiddenKey, Self.domain) as? [String] ?? [])
        let wanted = current.union(seenBundleIDs())
        if wanted != current { writeHidden(wanted.sorted() as CFArray) }
    }

    private func restoreBypass() {
        writeHidden(nil)
    }

    private func writeHidden(_ value: CFArray?) {
        CFPreferencesSetAppValue(Self.hiddenKey, value, Self.domain)
        // Without Full Disk Access the write is refused; the agent rebuilds the pill on every reload, so no note then.
        guard CFPreferencesAppSynchronize(Self.domain) else { return }
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                             CFNotificationName(Self.reloadNote as CFString), nil, nil, true)
    }

    // MARK: Now Playing pill

    private func applyPlayer() {
        playerObservation = hidePlayer
            ? NSWorkspace.shared.observe(\.runningApplications, options: [.initial]) { _, _ in
                Task { @MainActor in
                    NSRunningApplication.runningApplications(withBundleIdentifier: Hider.playerBundleID)
                        .forEach { $0.forceTerminate() }
                }
            }
            : nil
    }

    // MARK: login item

    private func setLaunchAtLogin() {
        do {
            if launchAtLogin { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("BoredPills: login item: \(error.localizedDescription)")
        }
        let enabled = SMAppService.mainApp.status == .enabled
        if enabled != launchAtLogin { launchAtLogin = enabled }
    }

    static func openFullDiskAccessSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
    }
}
