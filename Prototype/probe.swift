// Cloudy probe: proves that an app can remove and restore iCloud Drive downloads.
//
// Built two ways by Prototype/build.sh:
//   cloudy-probe        plain command-line tool, no sandbox (the "web download" case)
//   CloudyProbe.app     sandboxed app that only gets the folder it is handed (the App Store case)
//
// Both run the same self-test inside a folder of iCloud Drive: make two files, wait for them to
// upload, remove the downloads, check they became cloud-only, download them again, clean up.

import AppKit
import Foundation
import os

let logger = Logger(subsystem: "fm.beard.CloudyProbe", category: "probe")
let sandboxed = ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil

func say(_ text: String) {
    print(text)
    fflush(stdout)
    logger.notice("\(text, privacy: .public)")
}

struct ItemState: CustomStringConvertible {
    var ubiquitous = false
    var status = "?"
    var uploaded = false
    var uploading = false
    var downloading = false
    var logicalSize = 0
    var onDiskSize = 0

    var description: String {
        "ubiquitous=\(ubiquitous) status=\(status) uploaded=\(uploaded) uploading=\(uploading) "
            + "downloading=\(downloading) size=\(logicalSize) onDisk=\(onDiskSize)"
    }
}

func state(of url: URL) -> ItemState {
    // A fresh URL each time: resource values are cached on the URL object.
    let fresh = URL(fileURLWithPath: url.path)
    let keys: Set<URLResourceKey> = [
        .isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsUploadedKey,
        .ubiquitousItemIsUploadingKey, .ubiquitousItemIsDownloadingKey, .fileSizeKey,
        .totalFileAllocatedSizeKey,
    ]
    var result = ItemState()
    guard let values = try? fresh.resourceValues(forKeys: keys) else {
        result.status = "unreadable"
        return result
    }
    result.ubiquitous = values.isUbiquitousItem ?? false
    switch values.ubiquitousItemDownloadingStatus {
    case .some(.current): result.status = "current"
    case .some(.downloaded): result.status = "downloaded"
    case .some(.notDownloaded): result.status = "notDownloaded"
    default: result.status = "none"
    }
    result.uploaded = values.ubiquitousItemIsUploaded ?? false
    result.uploading = values.ubiquitousItemIsUploading ?? false
    result.downloading = values.ubiquitousItemIsDownloading ?? false
    result.logicalSize = values.fileSize ?? 0
    result.onDiskSize = values.totalFileAllocatedSize ?? 0
    return result
}

func xattrNames(of url: URL) -> [String] {
    let size = listxattr(url.path, nil, 0, XATTR_NOFOLLOW)
    guard size > 0 else { return [] }
    var buffer = [CChar](repeating: 0, count: size)
    let read = listxattr(url.path, &buffer, size, XATTR_NOFOLLOW)
    guard read > 0 else { return [] }
    return buffer.prefix(read).split(separator: 0).map { String(cString: Array($0) + [0]) }
}

/// Polls until `condition` holds or the time runs out. Returns how long it took, or nil on timeout.
func wait(upTo seconds: Double, _ what: String, until condition: () -> Bool) -> Double? {
    let start = Date()
    while Date().timeIntervalSince(start) < seconds {
        if condition() { return Date().timeIntervalSince(start) }
        Thread.sleep(forTimeInterval: 0.5)
    }
    say("  ✗ timed out after \(Int(seconds))s waiting for \(what)")
    return nil
}

@discardableResult
func selfTest(in root: URL) -> Bool {
    let fm = FileManager.default
    say("── Cloudy probe (\(sandboxed ? "SANDBOXED" : "not sandboxed")) ──")
    say("root: \(root.path)")
    let scoped = root.startAccessingSecurityScopedResource()
    defer { if scoped { root.stopAccessingSecurityScopedResource() } }
    say("security scope started: \(scoped)")
    say("root state: \(state(of: root))")

    let folder = root.appendingPathComponent("Cloudy Probe Test \(Int(Date().timeIntervalSince1970))")
    let sub = folder.appendingPathComponent("sub")
    let fileA = folder.appendingPathComponent("probe-a.bin")
    let fileB = sub.appendingPathComponent("probe-b.bin")
    var passed = true

    do {
        try fm.createDirectory(at: sub, withIntermediateDirectories: true)
        var bytes = [UInt8](repeating: 0, count: 2_000_000)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        try Data(bytes).write(to: fileA)
        try Data(bytes.reversed()).write(to: fileB)
    } catch {
        say("✗ could not create test files: \(error)")
        return false
    }
    say("1. created two 2 MB files")
    defer {
        do {
            try fm.removeItem(at: folder)
            say("7. cleaned up the test folder")
        } catch {
            say("✗ cleanup failed, remove by hand: \(folder.path) (\(error))")
        }
    }

    // Removing a download before the upload finishes must be refused; record what the error is.
    do {
        try fm.evictUbiquitousItem(at: fileA)
        say("2. evict before upload: accepted (state: \(state(of: fileA)))")
    } catch {
        let ns = error as NSError
        say("2. evict before upload: refused as expected (\(ns.domain) \(ns.code): \(ns.localizedDescription))")
    }

    guard let uploadTime = wait(upTo: 180, "upload", until: {
        state(of: fileA).uploaded && state(of: fileB).uploaded
    }) else {
        say("   A: \(state(of: fileA))")
        say("   B: \(state(of: fileB))")
        return false
    }
    say(String(format: "3. both uploaded after %.1fs", uploadTime))
    say("   A: \(state(of: fileA))")
    say("   xattrs A: \(xattrNames(of: fileA))")

    // Evict one file directly, and the other by evicting its parent folder.
    do {
        try fm.evictUbiquitousItem(at: fileA)
        say("4a. evict file: call succeeded")
    } catch {
        say("✗ 4a. evict file failed: \(error)")
        passed = false
    }
    do {
        try fm.evictUbiquitousItem(at: sub)
        say("4b. evict folder: call succeeded")
    } catch {
        say("   4b. evict folder failed (\((error as NSError).domain) \((error as NSError).code)); files must be evicted one by one")
    }
    if let t = wait(upTo: 60, "file A to become cloud-only", until: { state(of: fileA).status == "notDownloaded" }) {
        say(String(format: "    A is cloud-only after %.1fs: %@", t, state(of: fileA).description))
    } else {
        say("    A: \(state(of: fileA))")
        passed = false
    }
    if wait(upTo: 15, "file B (via folder) to become cloud-only", until: { state(of: fileB).status == "notDownloaded" }) != nil {
        say("    B is cloud-only via its folder: \(state(of: fileB))")
    } else {
        say("    B stayed local after folder evict: \(state(of: fileB)); evicting it directly")
        do {
            try fm.evictUbiquitousItem(at: fileB)
            _ = wait(upTo: 60, "file B to become cloud-only", until: { state(of: fileB).status == "notDownloaded" })
            say("    B: \(state(of: fileB))")
        } catch {
            say("✗   direct evict of B failed: \(error)")
            passed = false
        }
    }

    // Listing a folder of cloud-only files must not download them.
    let names = (try? fm.contentsOfDirectory(atPath: folder.path)) ?? []
    say("5. listing with cloud-only files: \(names.sorted()); A still \(state(of: fileA).status)")

    do {
        try fm.startDownloadingUbiquitousItem(at: fileA)
        try fm.startDownloadingUbiquitousItem(at: sub)
        say("6. download requested (file A, and folder 'sub')")
    } catch {
        say("✗ 6. download request failed: \(error)")
        passed = false
    }
    if let t = wait(upTo: 120, "file A to download", until: { state(of: fileA).status == "current" }) {
        say(String(format: "    A is local again after %.1fs: %@", t, state(of: fileA).description))
    } else {
        passed = false
    }
    if wait(upTo: 20, "file B (via folder) to download", until: { state(of: fileB).status == "current" }) != nil {
        say("    B came down via its folder: \(state(of: fileB))")
    } else {
        say("    B did not download via its folder: \(state(of: fileB)); files must be requested one by one")
    }

    say(passed ? "RESULT: PASS" : "RESULT: FAIL")
    return passed
}

func report(_ url: URL) {
    let fm = FileManager.default
    say("\(url.path)\n  \(state(of: url))\n  xattrs: \(xattrNames(of: url))")
    var isDirectory: ObjCBool = false
    guard fm.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else { return }
    for name in ((try? fm.contentsOfDirectory(atPath: url.path)) ?? []).sorted().prefix(40) {
        let child = url.appendingPathComponent(name)
        say("  \(name): \(state(of: child))  xattrs: \(xattrNames(of: child))")
    }
}

// MARK: - Entry points

final class ProbeDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        DispatchQueue.global().async {
            for url in urls { selfTest(in: url) }
            say("PROBE DONE")
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Nothing handed over within a few seconds: say so and leave.
        DispatchQueue.main.asyncAfter(deadline: .now() + 600) {
            say("PROBE TIMEOUT")
            NSApp.terminate(nil)
        }
    }
}

let arguments = CommandLine.arguments
if Bundle.main.bundlePath.hasSuffix(".app") {
    let delegate = ProbeDelegate()
    let app = NSApplication.shared
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
} else if arguments.count >= 3 {
    let url = URL(fileURLWithPath: (arguments[2] as NSString).expandingTildeInPath)
    switch arguments[1] {
    case "test": exit(selfTest(in: url) ? 0 : 1)
    case "status": report(url)
    case "evict":
        do { try FileManager.default.evictUbiquitousItem(at: url); say("evicted") } catch { say("failed: \(error)"); exit(1) }
    case "download":
        do { try FileManager.default.startDownloadingUbiquitousItem(at: url); say("requested") } catch { say("failed: \(error)"); exit(1) }
    default: say("unknown command \(arguments[1])"); exit(2)
    }
} else {
    say("usage: cloudy-probe test|status|evict|download <path inside iCloud Drive>")
    exit(2)
}
