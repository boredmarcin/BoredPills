import AppKit

/// Removes the plain icon that replaces the pill. macOS keeps that icon in the bar whatever its position, so this
/// uses the menu bar's assessment mode from the private MenuBarClientCore framework (macOS 27): while an assertion
/// is held, the bar shows only the listed system items and the listed apps' icons. Every running app is listed
/// except the icon's owner. macOS releases the assertion when BoredPills quits.
@MainActor
final class IconRemover: NSObject {
    private static let owner = "com.apple.accessibility.AXVisualSupportAgent"
    private static let configuration: NSObject.Type? = {
        dlopen("/System/Library/PrivateFrameworks/MenuBarClientCore.framework/Versions/A/MenuBarClientCore", RTLD_NOW)
        return NSClassFromString("MBAssessmentModeConfiguration") as? NSObject.Type
    }()
    private static let makeConfiguration = NSSelectorFromString("initWithAllowedSystemItems:allowedBundleIdentifiers:")
    private static let activate = NSSelectorFromString("activateWithConfiguration:completionHandler:")
    private static let invalidate = NSSelectorFromString("invalidate")

    /// The private classes exist, answer the calls made here, and BoredPills runs from /Applications:
    /// macOS keeps a listed app's icon only when the app runs from there, so from anywhere else BoredPills
    /// would remove its own icon.
    static var available: Bool {
        guard let configuration, let assertion = NSClassFromString("MBAssessmentModeAssertion") as? NSObject.Type else { return false }
        return configuration.instancesRespond(to: makeConfiguration) && assertion.instancesRespond(to: activate)
            && assertion.instancesRespond(to: invalidate) && Bundle.main.bundlePath.hasPrefix("/Applications/")
    }

    private var assertion: NSObject?
    private var replaced: NSObject?
    private var on = false

    override init() {
        super.init()
        // An app started later is not on the list yet and would lose its icon.
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(appLaunched),
                                                          name: NSWorkspace.didLaunchApplicationNotification, object: nil)
    }

    func set(on: Bool) {
        guard on != self.on else { return }
        self.on = on
        if on, Self.available { hold() } else { release() }
    }

    @objc private func appLaunched() { if on, Self.available { hold() } }

    /// Holds a new assertion for the apps running now; the one before it is let go once the new one is active.
    private func hold() {
        guard let configuration = Self.configuration, let assertionClass = NSClassFromString("MBAssessmentModeAssertion") as? NSObject.Type else { return }
        let apps = NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier).filter { $0 != Self.owner }
        // System items are numbered (0 battery, 2 clock, 6 Wi-Fi, 8 Control Center...); all of them stay.
        let items = (0..<32).map { NSNumber(value: $0) }
        guard let config = configuration.perform(NSSelectorFromString("alloc"))?.takeUnretainedValue()
            .perform(Self.makeConfiguration, with: items, with: apps)?.takeRetainedValue() else { return }
        _ = replaced?.perform(Self.invalidate)
        replaced = assertion
        let next = assertionClass.init()
        assertion = next
        let done: @convention(block) @Sendable (NSError?) -> Void = { [weak self] error in
            if let error { NSLog("BoredPills: menu bar restriction: \(error.localizedDescription)") }
            Task { @MainActor in self?.dropReplaced() }
        }
        _ = next.perform(Self.activate, with: config, with: unsafeBitCast(done, to: AnyObject.self))
    }

    private func dropReplaced() {
        _ = replaced?.perform(Self.invalidate)
        replaced = nil
    }

    private func release() {
        dropReplaced()
        _ = assertion?.perform(Self.invalidate)
        assertion = nil
    }
}
