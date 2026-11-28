import AppKit

/// Honors Settings ▸ "Hide Dock icon".
///
/// Cloudy starts as a menu-bar-only app (`LSUIElement`), so a hidden icon never flashes in the Dock,
/// and is promoted to a regular app at launch unless the icon is hidden. The setting is applied only
/// at launch: flipping the policy while running leaves AppKit glitches (a stale main menu, lost
/// focus), so the switch in Settings offers Quit & Reopen instead.
@MainActor
enum DockIcon {
    static let hiddenKey = "dockIconHidden"

    private static var desiredPolicy: NSApplication.ActivationPolicy {
        UserDefaults.standard.bool(forKey: hiddenKey) ? .accessory : .regular
    }

    /// The policy this launch runs under.
    private static var appliedPolicy: NSApplication.ActivationPolicy?

    static func apply() {
        appliedPolicy = desiredPolicy
        NSApp.setActivationPolicy(desiredPolicy)
    }

    /// Puts this launch's policy back if it changed underneath the app. Opening the running app again
    /// (Finder, Spotlight, `open`) resets the policy to the Info.plist default, which would take the
    /// Dock icon away from someone who wants it.
    static func reassertApplied() {
        guard let appliedPolicy, NSApp.activationPolicy() != appliedPolicy else { return }
        NSApp.setActivationPolicy(appliedPolicy)
    }

    /// True when the setting was changed since launch and is waiting for the app to reopen.
    static var needsRelaunch: Bool {
        (appliedPolicy ?? NSApp.activationPolicy()) != desiredPolicy
    }

    /// Opens a fresh copy of the app, then quits this one.
    static func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, _ in
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }
}
