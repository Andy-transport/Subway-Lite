import Foundation
import WidgetKit

// Widget timetable dedup (26C74): the LiveActivityWidget appex no
// longer bundles its own copy of timetable/*.json (only
// timetable/index.json stays as the fallback). Instead the main
// app copies its bundled timetable into the App Group container
// (group.com.SubwayLite.Au, timetable/ subfolder) on every
// launch, and WidgetData reads from there first, falling back to
// its own bundle (Watch companion, and the widget before the
// app's first launch — index + empty data, placeholder UI, no
// crash).
//
// Copy policy: a stamp file records the app version/build that
// last synced. Same stamp -> only missing or size-changed files
// are recopied (cheap no-op on ordinary launches); new stamp
// (app update) -> everything is recopied. Each file lands via a
// temp file + atomic replace in the same directory, so the
// widget can never read a half-written JSON. Stale .json files
// the bundle no longer carries are removed. Draft files never
// sync. If the App Group entitlement was stripped by a
// re-signing tool, containerURL is nil and this is a no-op —
// the widget degrades to its bundled index + no times, exactly
// like the pre-sync first launch.
enum WidgetTimetableSync {
    private static let appGroupID = "group.com.SubwayLite.Au"

    /// Fire-and-forget from didFinishLaunching: ~5 MB of JSON
    /// must never block the first frame.
    static func syncOnLaunch() {
        DispatchQueue.global(qos: .utility).async { sync() }
    }

    private static func sync() {
        let fm = FileManager.default
        guard let group = fm.containerURL(
                forSecurityApplicationGroupIdentifier: appGroupID),
              let srcDir = Bundle.main.resourceURL?
                .appendingPathComponent("timetable", isDirectory: true)
        else { return }
        let destDir = group.appendingPathComponent(
            "timetable", isDirectory: true)
        try? fm.createDirectory(
            at: destDir, withIntermediateDirectories: true)
        guard let names = try? fm.contentsOfDirectory(
                atPath: srcDir.path) else { return }
        let jsonNames = names.filter {
            $0.hasSuffix(".json") && !$0.hasSuffix(".draft.json")
        }.sorted()
        guard !jsonNames.isEmpty else { return }

        let info = Bundle.main.infoDictionary
        let stamp = ((info?["CFBundleShortVersionString"]
                        as? String) ?? "")
            + "/" + ((info?["CFBundleVersion"] as? String) ?? "")
        let stampURL = destDir.appendingPathComponent(".sync-stamp")
        let stampMatches =
            (try? String(contentsOf: stampURL, encoding: .utf8))
                == stamp

        var changed = false
        for name in jsonNames {
            let src = srcDir.appendingPathComponent(name)
            let dest = destDir.appendingPathComponent(name)
            if stampMatches, fm.fileExists(atPath: dest.path),
               fileSize(src) == fileSize(dest) {
                continue
            }
            let tmp = destDir.appendingPathComponent(".tmp-" + name)
            try? fm.removeItem(at: tmp)
            do {
                try fm.copyItem(at: src, to: tmp)
                if fm.fileExists(atPath: dest.path) {
                    _ = try fm.replaceItemAt(dest, withItemAt: tmp)
                } else {
                    try fm.moveItem(at: tmp, to: dest)
                }
                changed = true
            } catch {
                try? fm.removeItem(at: tmp)
            }
        }
        // Drop files an older build synced that this bundle no
        // longer carries, so the widget never serves a removed
        // city's stale table.
        if let existing = try? fm.contentsOfDirectory(
                atPath: destDir.path) {
            for name in existing
            where name.hasSuffix(".json")
                && !jsonNames.contains(name) {
                try? fm.removeItem(
                    at: destDir.appendingPathComponent(name))
                changed = true
            }
        }
        // Stamp last: a crash mid-sync leaves the old stamp, so
        // the next launch recopies instead of trusting a
        // half-synced set (the size check above also catches
        // missing/truncated files on its own).
        try? stamp.write(
            to: stampURL, atomically: true, encoding: .utf8)
        if changed {
            DispatchQueue.main.async {
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }

    private static func fileSize(_ url: URL) -> Int64? {
        ((try? FileManager.default.attributesOfItem(
            atPath: url.path))?[.size] as? NSNumber)?.int64Value
    }
}
