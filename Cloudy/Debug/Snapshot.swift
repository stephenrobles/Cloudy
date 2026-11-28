#if DEBUG
import AppKit
import SwiftUI

/// Debug builds only: `cloudy://snapshot` writes a PNG of each screen into the first folder Cloudy
/// manages, so the interface can be checked without clicking through it. `cloudy://demo` does the
/// same with sample folders at four times the size, for the App Store screenshots.
@MainActor
enum Snapshot {
    private static var windows: [NSWindow] = []

    /// `scale` is how many pixels each point becomes: 1 for a quick look, 4 for marketing images.
    static func write(into folder: URL, scale: CGFloat = 1) {
        let model = AppModel.shared
        let screens: [(String, AnyView)] = [
            ("panel", AnyView(PanelView())),
            ("welcome", AnyView(WelcomeView().padding(28).frame(width: 440))),
            ("settings-general", AnyView(GeneralSettings().frame(width: 520, height: 440))),
            ("settings-folders", AnyView(FolderSettings().frame(width: 520, height: 440))),
            ("settings-activity", AnyView(ActivitySettings().frame(width: 520, height: 440))),
        ]
        // The real Settings window, title bar included, to check how the tabs sit under it.
        WindowManager.shared.showSettings()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            guard let frame = WindowManager.shared.settingsWindow?.contentView?.superview,
                  let bitmap = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { return }
            frame.cacheDisplay(in: frame.bounds, to: bitmap)
            try? bitmap.representation(using: .png, properties: [:])?
                .write(to: folder.appendingPathComponent("cloudy-settings-window.png"))
        }
        for (name, view) in screens {
            let host = NSHostingView(rootView: view.environmentObject(model).background(Color(nsColor: .windowBackgroundColor)))
            let size = host.fittingSize
            let window = NSWindow(
                contentRect: NSRect(x: -5000, y: -5000, width: size.width, height: size.height),
                styleMask: [.borderless], backing: .buffered, defer: false
            )
            window.isReleasedWhenClosed = false
            window.contentView = host
            window.orderBack(nil)
            windows.append(window)
            // Give sizes time to be measured and lazy rows time to appear before capturing.
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                host.layoutSubtreeIfNeeded()
                guard let bitmap = NSBitmapImageRep(
                    bitmapDataPlanes: nil, pixelsWide: Int(host.bounds.width * scale), pixelsHigh: Int(host.bounds.height * scale),
                    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
                ) else { return }
                bitmap.size = host.bounds.size
                host.cacheDisplay(in: host.bounds, to: bitmap)
                try? bitmap.representation(using: .png, properties: [:])?
                    .write(to: folder.appendingPathComponent("cloudy-\(name).png"))
                window.close()
                windows.removeAll { $0 === window }
            }
        }
    }
}
#endif
