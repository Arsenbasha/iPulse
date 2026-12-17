import Foundation
import AppKit

struct BrowserDomainGroup: Identifiable, Sendable {
    var id: String { "\(browser):\(domain)" }
    let browser: String
    let bundleID: String
    let domain: String
    let tabCount: Int
    let titles: [String]
    let hasActiveTab: Bool
}

final class BrowserTabScanner: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.ipulse.browsertabs", qos: .utility)

    func scanAsync(completion: @escaping @Sendable ([String: [BrowserDomainGroup]]) -> Void) {
        queue.async {
            var result: [String: [BrowserDomainGroup]] = [:]

            // Only query browsers that are currently running to avoid launching closed apps!
            let runningIDs = Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleIdentifier })

            if runningIDs.contains("com.apple.Safari") {
                let groups = Self.querySafari()
                if !groups.isEmpty {
                    result["webkit:safari"] = groups
                }
            }

            let chromiumBrowsers: [(bundleID: String, appName: String, groupKey: String)] = [
                ("com.google.Chrome", "Google Chrome", "helper:chrome"),
                ("com.brave.Browser", "Brave Browser", "helper:brave"),
                ("company.thebrowser.Browser", "Arc", "helper:arc"),
                ("com.microsoft.edgemac", "Microsoft Edge", "helper:edge")
            ]

            for br in chromiumBrowsers where runningIDs.contains(br.bundleID) {
                let groups = Self.queryChromium(appName: br.appName, bundleID: br.bundleID)
                if !groups.isEmpty {
                    result[br.groupKey] = groups
                }
            }

            completion(result)
        }
    }

    private static func querySafari() -> [BrowserDomainGroup] {
        let script = """
        tell application "Safari"
            set out to ""
            repeat with w in windows
                try
                    set actTab to current tab of w
                    set actURL to URL of actTab
                on error
                    set actURL to ""
                end try
                repeat with t in tabs of w
                    try
                        set u to URL of t
                        set n to name of t
                        if u is not missing value then
                            set isAct to "0"
                            if u is equal to actURL then set isAct to "1"
                            set out to out & isAct & "||" & u & "||" & n & linefeed
                        end if
                    end try
                end repeat
            end repeat
            return out
        end tell
        """
        return parseTabOutput(runAppleScript(script), browser: "Safari", bundleID: "com.apple.Safari")
    }

    private static func queryChromium(appName: String, bundleID: String) -> [BrowserDomainGroup] {
        let script = """
        tell application "\(appName)"
            set out to ""
            repeat with w in windows
                try
                    set actURL to URL of active tab of w
                on error
                    set actURL to ""
                end try
                repeat with t in tabs of w
                    try
                        set u to URL of t
                        set n to title of t
                        if u is not missing value then
                            set isAct to "0"
                            if u is equal to actURL then set isAct to "1"
                            set out to out & isAct & "||" & u & "||" & n & linefeed
                        end if
                    end try
                end repeat
            end repeat
            return out
        end tell
        """
        return parseTabOutput(runAppleScript(script), browser: appName, bundleID: bundleID)
    }

    private static func runAppleScript(_ source: String) -> String? {
        var errorDict: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return nil }
        let desc = script.executeAndReturnError(&errorDict)
        if errorDict != nil {
            return nil
        }
        return desc.stringValue
    }

    private static func parseTabOutput(_ raw: String?, browser: String, bundleID: String) -> [BrowserDomainGroup] {
        guard let raw, !raw.isEmpty else { return [] }

        struct Bucket {
            var titles: [String] = []
            var count: Int = 0
            var active: Bool = false
        }

        var buckets: [String: Bucket] = [:]
        for line in raw.components(separatedBy: .newlines) where !line.isEmpty {
            let parts = line.components(separatedBy: "||")
            guard parts.count >= 3 else { continue }
            let isAct = parts[0] == "1"
            let urlStr = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
            let title = parts[2].trimmingCharacters(in: .whitespacesAndNewlines)

            let domain = extractCleanDomain(urlStr)
            var b = buckets[domain] ?? Bucket()
            b.count += 1
            if isAct { b.active = true }
            if !title.isEmpty && b.titles.count < 4 && !b.titles.contains(title) {
                b.titles.append(title)
            }
            buckets[domain] = b
        }

        return buckets.map { domain, b in
            BrowserDomainGroup(
                browser: browser,
                bundleID: bundleID,
                domain: domain,
                tabCount: b.count,
                titles: b.titles,
                hasActiveTab: b.active
            )
        }.sorted { a, b in
            if a.hasActiveTab != b.hasActiveTab { return a.hasActiveTab }
            if a.tabCount != b.tabCount { return a.tabCount > b.tabCount }
            return a.domain < b.domain
        }
    }

    private static func extractCleanDomain(_ urlString: String) -> String {
        if let url = URL(string: urlString), let host = url.host, !host.isEmpty {
            return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        }
        if urlString.hasPrefix("file://") { return "Archivo local" }
        if urlString.hasPrefix("about:") || urlString.hasPrefix("chrome://") || urlString.hasPrefix("favorites://") {
            return "Página interna"
        }
        return "Otra pestaña"
    }
}
