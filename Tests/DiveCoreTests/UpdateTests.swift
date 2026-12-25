import Foundation
import Testing
@testable import DiveCore

@Test func comparesVersions() {
    func v(_ s: String) -> SemVer { SemVer(s)! }
    #expect(v("0.6.0") < v("0.6.1"))
    #expect(v("0.6.9") < v("0.10.0"))
    #expect(v("v1.2.3") == v("1.2.3"))
    #expect(v("1.2") == v("1.2.0"))
    #expect(v("1.2.3+abc123") == v("1.2.3"))
    #expect(v("1.0.0-beta.2") < v("1.0.0-beta.10"))
    #expect(v("1.0.0-beta") < v("1.0.0"))
    #expect(v("1.0.0-alpha") < v("1.0.0-alpha.1"))
    #expect(v("1.0.0-1") < v("1.0.0-alpha"))
    #expect(!(v("2.0.0") < v("1.9.9")))
    for bad in ["", "v", "1.2.3.4", "1..2", "a.b.c", "1.2.x", "1.2.3-", "-1.2.3", "1.2.3-a..b"] {
        #expect(SemVer(bad) == nil, "\(bad)")
    }
}

private let validDigest = "sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"

private let sample = """
{"tag_name": "v0.7.0", "html_url": "https://github.com/zd74-dotcom/osmodive/releases/tag/v0.7.0", "assets": [
 {"name": "OsmoDive-mac.zip", "size": 1000, "browser_download_url": "https://github.com/zd74-dotcom/osmodive/releases/download/v0.7.0/OsmoDive-mac.zip", "digest": "\(validDigest)"},
 {"name": "OsmoDive-mac-zero.zip", "size": 0, "browser_download_url": "https://github.com/zd74-dotcom/osmodive/releases/download/v0.7.0/OsmoDive-mac-zero.zip", "digest": "\(validDigest)"},
 {"name": "OsmoDive-mac-nodigest.zip", "size": 100, "browser_download_url": "https://github.com/zd74-dotcom/osmodive/releases/download/v0.7.0/OsmoDive-mac-nodigest.zip"},
 {"name": "OsmoDive-mac-short.zip", "size": 100, "browser_download_url": "https://github.com/zd74-dotcom/osmodive/releases/download/v0.7.0/OsmoDive-mac-short.zip", "digest": "sha256:00"},
 {"name": "OsmoDive-mac-trav.zip", "size": 100, "browser_download_url": "https://github.com/zd74-dotcom/osmodive/releases/download/../../attacker/repo/releases/download/v1/OsmoDive-mac-trav.zip", "digest": "\(validDigest)"},
 {"name": "OsmoDive-mac-pct.zip", "size": 100, "browser_download_url": "https://github.com/zd74-dotcom/osmodive/releases/download/%2e%2e/OsmoDive-mac-pct.zip", "digest": "\(validDigest)"},
 {"name": "OsmoDive-mac-query.zip", "size": 100, "browser_download_url": "https://github.com/zd74-dotcom/osmodive/releases/download/v0.7.0/OsmoDive-mac-query.zip?foo=bar", "digest": "\(validDigest)"},
 {"name": "OsmoDive-mac-evil.zip", "size": 5, "browser_download_url": "https://evil.example/OsmoDive-mac-evil.zip", "digest": "\(validDigest)"}
]}
"""

@Test func readsTheLatestRelease() throws {
    let r = try JSONDecoder().decode(Release.self, from: Data(sample.utf8))
    #expect(r.version == SemVer("0.7.0"))
    #expect(Updates.newer(r, than: "0.6.0") != nil)
    #expect(Updates.newer(r, than: "0.7.0") == nil)
    #expect(Updates.newer(r, than: "0.8.0") == nil)
    #expect(Updates.newer(r, than: "not a version") == nil)
}

@Test func picksOnlyTheExpectedAssetAndValidatesURLs() throws {
    let r = try JSONDecoder().decode(Release.self, from: Data(sample.utf8))
    let ok = try #require(r.asset(named: "OsmoDive-mac.zip"))
    #expect(ok.size == 1000)
    #expect(ok.sha256 == "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")
    for rejected in [
        "OsmoDive-mac-zero.zip",
        "OsmoDive-mac-nodigest.zip",
        "OsmoDive-mac-short.zip",
        "OsmoDive-mac-trav.zip",
        "OsmoDive-mac-pct.zip",
        "OsmoDive-mac-query.zip",
        "OsmoDive-mac-evil.zip",
    ] {
        #expect(r.asset(named: rejected) == nil, "\(rejected)")
    }
    #expect(Updates.isValidDownloadURL("https://github.com/zd74-dotcom/osmodive/releases/download/v0.8.0/OsmoDive-mac.zip", assetName: "OsmoDive-mac.zip"))
    #expect(!Updates.isValidDownloadURL("https://github.com/shreyvaughn/osmodive/releases/download/v0.8.0/OsmoDive-mac.zip", assetName: "OsmoDive-mac.zip"))
    #expect(!Updates.isValidDownloadURL("https://github.com/zd74-dotcom/osmodive/releases/download/../../attacker/repo/releases/download/v1/OsmoDive-mac.zip", assetName: "OsmoDive-mac.zip"))
    #expect(!Updates.isValidDownloadURL("https://github.com/zd74-dotcom/osmodive/releases/download/v0.8.0/OsmoDive-mac.zip#frag", assetName: "OsmoDive-mac.zip"))
    #expect(!Updates.isValidDownloadURL("http://github.com/zd74-dotcom/osmodive/releases/download/v0.8.0/OsmoDive-mac.zip", assetName: "OsmoDive-mac.zip"))

    #expect(Updates.isValidReleasePage("https://github.com/zd74-dotcom/osmodive/releases/tag/v0.8.0") != nil)
    for badPage in [
        "https://github.com/zd74-dotcom/osmodive/releases/tag/../other",
        "https://github.com/zd74-dotcom/osmodive/releases/tag/%2e%2e",
        "https://github.com/shreyvaughn/osmodive/releases/tag/v0.8.0",
        "https://github.com/zd74-dotcom/osmodive/releases/tag/v0.8.0?x=1",
        "https://github.com/zd74-dotcom/osmodive/releases/tag/v0.8.0#x",
        "http://github.com/zd74-dotcom/osmodive/releases/tag/v0.8.0",
    ] {
        #expect(Updates.isValidReleasePage(badPage) == nil, "\(badPage)")
    }
}

@Test func quotesPathsForTheShell() {
    #expect(Updates.quoted("/Users/a b/osmodive") == "'/Users/a b/osmodive'")
    #expect(Updates.quoted("/tmp/it's") == "'/tmp/it'\\''s'")
}

/// Runs a program and returns its output, or nil when it fails.
@discardableResult private func run(_ tool: String, _ args: [String], in dir: String? = nil) -> String? {
    let p = Process(), out = Pipe()
    p.executableURL = URL(fileURLWithPath: tool)
    p.arguments = args
    if let dir { p.currentDirectoryURL = URL(fileURLWithPath: dir) }
    p.standardOutput = out; p.standardError = out
    p.environment = ["PATH": "/usr/bin:/bin", "HOME": NSTemporaryDirectory(), "GIT_CONFIG_NOSYSTEM": "1",
                     "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@example.com", "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.com"]
    guard (try? p.run()) != nil else { return nil }
    let data = out.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return p.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : nil
}

@Test func updatesAPlainCloneOnly() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("osmodive-update-\(UUID().uuidString)").path
    let origin = root + "/origin.git", clone = root + "/my clone", other = root + "/other", link = root + "/link"
    defer { try? FileManager.default.removeItem(atPath: root) }
    try FileManager.default.createDirectory(atPath: root, withIntermediateDirectories: true)
    #expect(run("/usr/bin/git", ["init", "-q", "--bare", "-b", "main", origin]) != nil)
    #expect(run("/usr/bin/git", ["clone", "-q", origin, other]) != nil)
    try FileManager.default.createDirectory(atPath: other + "/Support", withIntermediateDirectories: true)
    try "#!/bin/zsh\necho installed $(cat VERSION)\n".write(toFile: other + "/Support/install", atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: other + "/Support/install")
    try "0.6.0\n".write(toFile: other + "/VERSION", atomically: true, encoding: .utf8)
    #expect(run("/usr/bin/git", ["-C", other, "checkout", "-q", "-b", "main"]) != nil)
    #expect(run("/usr/bin/git", ["-C", other, "add", "."]) != nil)
    #expect(run("/usr/bin/git", ["-C", other, "commit", "-q", "-m", "one"]) != nil)
    #expect(run("/usr/bin/git", ["-C", other, "push", "-q", "origin", "main"]) != nil)
    #expect(run("/usr/bin/git", ["clone", "-q", origin, clone]) != nil)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: clone)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: clone + "/Support/install")

    // Default allowed remotes require zd74-dotcom/osmodive, so a local origin is refused.
    #expect(Updates.readyClone(clone) == nil)
    #expect(Updates.readyClone(clone, allowedRemotes: [origin]) == clone)
    #expect(Updates.readyClone(root + "/missing", allowedRemotes: [origin]) == nil)
    #expect(Updates.readyClone("", allowedRemotes: [origin]) == nil)

    // Untracked files, changed tracked files, and non-main branches are refused.
    try "x".write(toFile: clone + "/notes.txt", atomically: true, encoding: .utf8)
    #expect(Updates.readyClone(clone, allowedRemotes: [origin]) == nil)
    try FileManager.default.removeItem(atPath: clone + "/notes.txt")
    #expect(Updates.readyClone(clone, allowedRemotes: [origin]) == clone)

    try "0.5.0\n".write(toFile: clone + "/VERSION", atomically: true, encoding: .utf8)
    #expect(Updates.readyClone(clone, allowedRemotes: [origin]) == nil)
    #expect(run("/usr/bin/git", ["-C", clone, "checkout", "-q", "VERSION"]) != nil)
    #expect(run("/usr/bin/git", ["-C", clone, "checkout", "-q", "-b", "mine"]) != nil)
    #expect(Updates.readyClone(clone, allowedRemotes: [origin]) == nil)
    #expect(run("/usr/bin/git", ["-C", clone, "checkout", "-q", "main"]) != nil)

    // Custom executable hooks, hooksPath, fsmonitor, world-writable directories, and symlinks are refused.
    let hook = clone + "/.git/hooks/post-merge"
    try "#!/bin/sh\nexit 0\n".write(toFile: hook, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: hook)
    #expect(Updates.readyClone(clone, allowedRemotes: [origin]) == nil)
    try FileManager.default.removeItem(atPath: hook)

    #expect(run("/usr/bin/git", ["-C", clone, "config", "--local", "core.hooksPath", "/tmp"]) != nil)
    #expect(Updates.readyClone(clone, allowedRemotes: [origin]) == nil)
    #expect(run("/usr/bin/git", ["-C", clone, "config", "--local", "--unset", "core.hooksPath"]) != nil)

    #expect(run("/usr/bin/git", ["-C", clone, "config", "--local", "core.fsmonitor", "/bin/true"]) != nil)
    #expect(Updates.readyClone(clone, allowedRemotes: [origin]) == nil)
    #expect(run("/usr/bin/git", ["-C", clone, "config", "--local", "--unset", "core.fsmonitor"]) != nil)

    try FileManager.default.setAttributes([.posixPermissions: 0o777], ofItemAtPath: clone)
    #expect(Updates.readyClone(clone, allowedRemotes: [origin]) == nil)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: clone)

    try FileManager.default.createSymbolicLink(atPath: link, withDestinationURL: URL(fileURLWithPath: clone))
    #expect(!Updates.safeOwnership(link))
    #expect(Updates.readyClone(link, allowedRemotes: [origin]) == nil)
    try FileManager.default.removeItem(atPath: link)

    #expect(Updates.readyClone(clone, allowedRemotes: [origin]) == clone)

    // A new version lands on GitHub; the Terminal script pulls it and runs Support/install.
    try "0.7.0\n".write(toFile: other + "/VERSION", atomically: true, encoding: .utf8)
    #expect(run("/usr/bin/git", ["-C", other, "commit", "-q", "-am", "two"]) != nil)
    #expect(run("/usr/bin/git", ["-C", other, "push", "-q", "origin", "main"]) != nil)
    let script = root + "/Update OsmoDive.command"
    try Updates.terminalScript(clone: clone, page: Updates.releases).write(toFile: script, atomically: true, encoding: .utf8)
    let out = run("/bin/zsh", [script]) ?? ""
    #expect(out.contains("installed 0.7.0"), "\(out)")
    #expect(out.contains("OsmoDive is up to date"))
    #expect(Updates.terminalScript(clone: "/a/it's", page: Updates.releases).contains("cd '/a/it'\\''s' ||"))
}

@Test func permissionRowsAreClearedOnlyWhenTheSignatureChanged() {
    func stale(_ path: String = "/Applications/OsmoDive.app", changed: Bool = true, trusted: Bool = false, pictures: Bool = true, sees: Bool = false) -> [String] {
        Updates.stalePermissions(path: path, signerChanged: changed, trusted: trusted, pictures: pictures, sees: sees)
    }
    // An update with the same certificate touches nothing, whatever macOS answers at the start.
    for trusted in [true, false] { for sees in [true, false] { #expect(stale(changed: false, trusted: trusted, sees: sees).isEmpty) } }
    #expect(stale() == ["Accessibility", "ScreenCapture"])
    // Working permissions are never touched.
    #expect(stale(trusted: true, sees: true).isEmpty)
    #expect(stale(trusted: true) == ["ScreenCapture"])
    #expect(stale(pictures: false) == ["Accessibility"])
    // A test copy never touches the installed app's permissions.
    #expect(stale("/Users/me/osmodive/.build/OsmoDive.app").isEmpty)
}
