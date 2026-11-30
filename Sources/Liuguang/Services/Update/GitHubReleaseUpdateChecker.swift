import AppKit
import Foundation

/// Checks the GitHub release list at launch and offers the latest release when it is newer than the running app.
/// Unlike Sparkle this only informs: it never downloads or installs anything, so it needs no update-feed signature.
@MainActor
final class GitHubReleaseUpdateChecker {
    static let shared = GitHubReleaseUpdateChecker()

    private struct Release: Decodable {
        let tag_name: String
        let html_url: URL
        let draft: Bool
        let prerelease: Bool
    }

    private let session: URLSession
    private let defaults: UserDefaults
    private let lastCheckKey = "GitHubReleaseUpdateChecker.lastCheckDay"

    init(session: URLSession = .shared, defaults: UserDefaults = .standard) {
        self.session = session
        self.defaults = defaults
    }

    /// One automatic check per day. A manual check from Settings can call `check()` directly.
    func checkIfNeeded() {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let today = formatter.string(from: Date())
        guard defaults.string(forKey: lastCheckKey) != today else { return }
        defaults.set(today, forKey: lastCheckKey)
        Task { [weak self] in await self?.check() }
    }

    func check() async {
        guard let (data, response) = try? await session.data(from: AppLinks.latestReleaseAPIURL),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let release = try? JSONDecoder().decode(Release.self, from: data),
              !release.draft && !release.prerelease,
              Self.isNewer(release.tag_name, than: Self.currentVersion)
        else { return }
        offer(release)
    }

    nonisolated static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    }

    /// Compares dotted version numbers, ignoring a leading `v` on the release tag. A version that cannot be parsed
    /// never produces an update prompt: a malformed tag is not proof of a newer release.
    nonisolated static func isNewer(_ remote: String, than current: String) -> Bool {
        let remoteParts = numbers(in: remote)
        let currentParts = numbers(in: current)
        guard !remoteParts.isEmpty, !currentParts.isEmpty else { return false }
        let count = max(remoteParts.count, currentParts.count)
        let left = remoteParts + Array(repeating: 0, count: count - remoteParts.count)
        let right = currentParts + Array(repeating: 0, count: count - currentParts.count)
        return right.lexicographicallyPrecedes(left)
    }

    private nonisolated static func numbers(in version: String) -> [Int] {
        let trimmed = version.hasPrefix("v") ? String(version.dropFirst()) : version
        let parts = trimmed.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy(\.isNumber) }) else { return [] }
        return parts.compactMap { Int($0) }
    }

    private func offer(_ release: Release) {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "发现新版本 \(release.tag_name)"
        alert.informativeText = "当前版本 \(Self.currentVersion)。是否前往 GitHub Release 页面下载？"
        alert.addButton(withTitle: "前往下载")
        alert.addButton(withTitle: "稍后")
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(release.html_url)
        }
    }
}
