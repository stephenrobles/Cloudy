#if APPSTORE
import Observation

/// The App Store delivers updates, so this build has no updater; the stub keeps call sites uniform.
@MainActor
@Observable
final class AppUpdater {
    static let shared = AppUpdater()
    static let isAvailable = false
    let canCheckForUpdates = false
    var automaticallyChecksForUpdates = false
    func checkForUpdates() {}
}
#else
import AppKit
import Combine
import Observation
import Sparkle

/// Sparkle updates from the feed in Config/Info.plist (SUFeedURL), for the direct download build.
/// Updates must be signed with the EdDSA key in the release Mac's keychain (account "cloudy");
/// see Tools/release.sh.
@MainActor
@Observable
final class AppUpdater: NSObject, SPUStandardUserDriverDelegate {
    static let shared = AppUpdater()
    static let isAvailable = true

    @ObservationIgnored private var controller: SPUStandardUpdaterController!
    @ObservationIgnored private var cancellable: AnyCancellable?

    private(set) var canCheckForUpdates = false

    var automaticallyChecksForUpdates: Bool {
        get {
            access(keyPath: \.automaticallyChecksForUpdates)
            return controller.updater.automaticallyChecksForUpdates
        }
        set {
            withMutation(keyPath: \.automaticallyChecksForUpdates) {
                controller.updater.automaticallyChecksForUpdates = newValue
            }
        }
    }

    private override init() {
        super.init()
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: self)
        cancellable = controller.updater.publisher(for: \.canCheckForUpdates)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in
                MainActor.assumeIsolated { self?.canCheckForUpdates = value }
            }
    }

    func checkForUpdates() {
        NSApp.activate()
        controller.checkForUpdates(nil)
    }

    // MARK: - SPUStandardUserDriverDelegate

    /// A menu bar app is rarely frontmost, so let Sparkle use its gentle reminders for scheduled
    /// checks instead of putting a window over whatever the person is doing.
    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    nonisolated func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        // Bring the update window forward, since this app is never frontmost on its own.
        if handleShowingUpdate {
            DispatchQueue.main.async { NSApp.activate() }
        }
    }
}
#endif
