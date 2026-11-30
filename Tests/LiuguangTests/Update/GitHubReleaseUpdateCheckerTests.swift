import Testing

@testable import Liuguang

struct GitHubReleaseUpdateCheckerTests {
    @Test func aNewerReleaseTagIsOffered() {
        #expect(GitHubReleaseUpdateChecker.isNewer("v1.2.0", than: "1.1.0"))
        #expect(GitHubReleaseUpdateChecker.isNewer("v1.2.1", than: "1.2.0"))
        #expect(GitHubReleaseUpdateChecker.isNewer("v2.0.0", than: "1.9.9"))
        #expect(GitHubReleaseUpdateChecker.isNewer("v1.2", than: "1.2.0") == false)
    }

    @Test func theSameOrAnOlderTagIsNotOffered() {
        #expect(!GitHubReleaseUpdateChecker.isNewer("v1.2.0", than: "1.2.0"))
        #expect(!GitHubReleaseUpdateChecker.isNewer("v1.1.0", than: "1.2.0"))
        #expect(!GitHubReleaseUpdateChecker.isNewer("1.2.0", than: "1.2.0"))
    }

    @Test func aMalformedVersionNeverTriggersAnUpdate() {
        #expect(!GitHubReleaseUpdateChecker.isNewer("latest", than: "1.2.0"))
        #expect(!GitHubReleaseUpdateChecker.isNewer("v1.2.beta", than: "1.0.0"))
        #expect(!GitHubReleaseUpdateChecker.isNewer("v1.2.0", than: ""))
    }
}
